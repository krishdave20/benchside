import AVFoundation
import Speech

/// Apple's older recognizer, on the device only. Used before iOS 26, and when the newer models
/// are not on the phone.
@MainActor final class OnDeviceListener: SpeechListening {
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en_US"))
    private let microphone = Microphone()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var stream: AsyncThrowingStream<Transcript, any Error>.Continuation?

    var hasToAskPermission: Bool { Microphone.hasToAskPermission }

    func prepare() async -> ListenProblem? {
        if let problem = await Microphone.askPermission() { return problem }
        // iOS ignores `requiresOnDeviceRecognition` when this is false and would use a server.
        guard let recognizer, recognizer.supportsOnDeviceRecognition else { return .notOnDevice }
        guard recognizer.isAvailable else { return .unavailable }
        return nil
    }

    func listen(for phrases: [String], isHandsFree: Bool) -> AsyncThrowingStream<Transcript, any Error> {
        cancel()
        let (stream, continuation) = AsyncThrowingStream<Transcript, any Error>.makeStream()
        self.stream = continuation

        // Checked again here, so no path can start a task without it.
        guard let recognizer, recognizer.supportsOnDeviceRecognition else {
            end(throwing: .notOnDevice)
            return stream
        }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.contextualStrings = phrases
        request.taskHint = .dictation
        self.request = request
        var ear: NameEar?
        do throws(ListenProblem) {
            try microphone.start(isHandsFree: isHandsFree, onInterruption: { [weak self] in self?.end(throwing: .stopped) }) { source in
                ear = isHandsFree ? NameEar(source: source) : nil
                return Self.feed(request, ear)
            }
            task = Self.recognize(request, with: recognizer, ear, into: continuation)
        } catch {
            end(throwing: error)
        }
        return stream
    }

    func finish() {
        microphone.stop()
        request?.endAudio()
    }

    func cancel() { end(throwing: nil) }

    func release() { microphone.release() }

    private func end(throwing problem: ListenProblem?) {
        microphone.stop()
        task?.cancel()
        task = nil
        request = nil
        stream?.finish(throwing: problem)
        stream = nil
    }

    // MARK: Callbacks from other threads

    private nonisolated static func feed(
        _ request: SFSpeechAudioBufferRecognitionRequest, _ ear: NameEar?
    ) -> @Sendable (AVAudioPCMBuffer) -> Void {
        // `append` is made to be called from the audio thread, which Swift cannot check.
        nonisolated(unsafe) let request = request
        return {
            ear?.hear($0)
            request.append($0)
        }
    }

    private nonisolated static func recognize(
        _ request: SFSpeechAudioBufferRecognitionRequest, with recognizer: SFSpeechRecognizer,
        _ ear: NameEar?, into stream: AsyncThrowingStream<Transcript, any Error>.Continuation
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            if let result {
                stream.yield(
                    Transcript(
                        text: result.bestTranscription.formattedString, isFinal: result.isFinal,
                        hasName: ear?.hasHeardName ?? false,
                        guesses: result.transcriptions.map(\.formattedString)))
                if result.isFinal { stream.finish() }
            }
            if let error {
                // 1110 is the recognizer's "no speech detected". Apple does not document it, so
                // if it ever changes, the person sees "stopped early" instead.
                stream.finish(throwing: (error as NSError).code == 1110 ? ListenProblem.noSpeech : .stopped)
            }
        }
    }
}
