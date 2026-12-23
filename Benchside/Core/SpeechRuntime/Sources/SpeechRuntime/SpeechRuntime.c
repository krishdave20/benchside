#include "SpeechRuntime.h"

#include <onnxruntime/onnxruntime_c_api.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

struct speech_session {
    const OrtApi *api;
    OrtEnv *env;
    OrtSession *session;
    OrtMemoryInfo *memory;
};

/// True when `status` is a success. Otherwise writes the message and frees the status.
static bool ok(const OrtApi *api, OrtStatus *status, char *error, size_t error_size) {
    if (status == NULL) return true;
    snprintf(error, error_size, "%s", api->GetErrorMessage(status));
    api->ReleaseStatus(status);
    return false;
}

speech_session *speech_session_open(const char *model_path, int threads, char *error, size_t error_size) {
    // The pinned version has no telemetry. This is a second lock in case someone raises it:
    // later versions read this variable before they send anything.
    setenv("ORT_DISABLE_TELEMETRY", "1", 1);

    const OrtApi *api = OrtGetApiBase()->GetApi(ORT_API_VERSION);
    speech_session *self = api ? calloc(1, sizeof *self) : NULL;
    if (self == NULL) {
        snprintf(error, error_size, "ONNX Runtime did not start");
        return NULL;
    }
    self->api = api;

    OrtSessionOptions *options = NULL;
    bool opened = ok(api, api->CreateEnv(ORT_LOGGING_LEVEL_ERROR, "speech", &self->env), error, error_size)
        && ok(api, api->CreateSessionOptions(&options), error, error_size)
        && ok(api, api->SetIntraOpNumThreads(options, threads), error, error_size)
        // Otherwise the threads keep a core busy while they wait, which costs battery.
        && ok(api, api->AddSessionConfigEntry(options, "session.intra_op.allow_spinning", "0"), error, error_size)
        && ok(api, api->CreateSession(self->env, model_path, options, &self->session), error, error_size)
        && ok(api, api->CreateCpuMemoryInfo(OrtArenaAllocator, OrtMemTypeDefault, &self->memory), error, error_size);
    if (options) api->ReleaseSessionOptions(options);
    if (opened) return self;
    speech_session_close(self);
    return NULL;
}

bool speech_session_run(
    speech_session *self, const int64_t *tokens, size_t token_count, const float *style, size_t style_count,
    float speed, float **samples, size_t *sample_count, char *error, size_t error_size) {
    const OrtApi *api = self->api;
    const int64_t token_shape[] = {1, (int64_t)token_count};
    const int64_t style_shape[] = {1, (int64_t)style_count};
    const int64_t speed_shape[] = {1};
    const char *input_names[] = {"input_ids", "style", "speed"};
    const char *output_names[] = {"waveform"};
    OrtValue *inputs[3] = {NULL, NULL, NULL};
    OrtValue *output = NULL;
    OrtTensorTypeAndShapeInfo *shape = NULL;
    float *data = NULL;
    size_t count = 0;
    *samples = NULL;
    *sample_count = 0;

    // The tensors borrow the caller's memory. ONNX Runtime does not write to its inputs, so
    // casting const away is safe.
    bool done = ok(api, api->CreateTensorWithDataAsOrtValue(
                       self->memory, (void *)tokens, token_count * sizeof *tokens, token_shape, 2,
                       ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64, &inputs[0]), error, error_size)
        && ok(api, api->CreateTensorWithDataAsOrtValue(
                       self->memory, (void *)style, style_count * sizeof *style, style_shape, 2,
                       ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT, &inputs[1]), error, error_size)
        && ok(api, api->CreateTensorWithDataAsOrtValue(
                       self->memory, &speed, sizeof speed, speed_shape, 1,
                       ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT, &inputs[2]), error, error_size)
        && ok(api, api->Run(self->session, NULL, input_names, (const OrtValue *const *)inputs, 3,
                            output_names, 1, &output), error, error_size)
        && ok(api, api->GetTensorTypeAndShape(output, &shape), error, error_size)
        && ok(api, api->GetTensorShapeElementCount(shape, &count), error, error_size)
        && ok(api, api->GetTensorMutableData(output, (void **)&data), error, error_size);

    if (done) {
        *samples = malloc(count * sizeof **samples);
        done = *samples != NULL;
        if (done) {
            memcpy(*samples, data, count * sizeof **samples);
            *sample_count = count;
        } else {
            snprintf(error, error_size, "Not enough memory for the audio");
        }
    }

    if (shape) api->ReleaseTensorTypeAndShapeInfo(shape);
    if (output) api->ReleaseValue(output);
    for (int i = 0; i < 3; i++) {
        if (inputs[i]) api->ReleaseValue(inputs[i]);
    }
    return done;
}

void speech_samples_free(float *samples) { free(samples); }

void speech_session_close(speech_session *self) {
    if (self == NULL) return;
    if (self->memory) self->api->ReleaseMemoryInfo(self->memory);
    if (self->session) self->api->ReleaseSession(self->session);
    if (self->env) self->api->ReleaseEnv(self->env);
    free(self);
}
