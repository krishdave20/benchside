#ifndef SPEECH_RUNTIME_H
#define SPEECH_RUNTIME_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// The little of ONNX Runtime that a Kokoro speech model needs. Plain C, because Swift can call
// it directly while ONNX Runtime's own table of function pointers is awkward from Swift.
//
// Use one session from one thread at a time. On failure a function returns NULL or false and
// writes a message, cut to fit, into `error`.

typedef struct speech_session speech_session;

speech_session *_Nullable speech_session_open(
    const char *_Nonnull model_path, int threads, char *_Nonnull error, size_t error_size);

/// Turns tokens into 24 kHz mono samples. Free them with speech_samples_free.
bool speech_session_run(
    speech_session *_Nonnull session, const int64_t *_Nonnull tokens, size_t token_count,
    const float *_Nonnull style, size_t style_count, float speed,
    float *_Nullable *_Nonnull samples, size_t *_Nonnull sample_count,
    char *_Nonnull error, size_t error_size);

void speech_samples_free(float *_Nullable samples);
void speech_session_close(speech_session *_Nullable session);

#endif
