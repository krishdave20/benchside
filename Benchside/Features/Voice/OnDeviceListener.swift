import AVFoundation
import Speech

/// The microphone and Apple's recognizer, on the device only.
@MainActor final class OnDeviceListener: SpeechListening {
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en_US"))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var stream: AsyncThrowingStream<Transcript, any Error>.Continuation?
    private var isActive = false
    private var observers: [any NSObjectProtocol] = []

    var hasToAskPermission: Bool {
        AVAudioApplication.shared.recordPermission == .undetermined
            || SFSpeechRecognizer.authorizationStatus() == .notDetermined
    }

    // MARK: Getting ready

    func prepare() async -> ListenProblem? {
        guard await AVAudioApplication.requestRecordPermission() else { return .microphoneOff }
        switch await Self.requestSpeechPermission() {
        case .authorized: break
        case .restricted: return .restricted
        default: return .speechOff
        }
        // iOS ignores `requiresOnDeviceRecognition` when this is false and would use a server.
        guard let recognizer, recognizer.supportsOnDeviceRecognition else { return .notOnDevice }
        guard recognizer.isAvailable else { return .unavailable }
        return nil
    }

    private func activateSession(isHandsFree: Bool) throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(
            .playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP, isHandsFree ? .mixWithOthers : .duckOthers])
        // Without this, iOS mutes haptics while the microphone is on.
        try session.setAllowHapticsAndSystemSoundsDuringRecording(true)
        try session.setActive(true)
        isActive = true
    }

    /// `nonisolated` matters. The system calls back on a background thread, and a closure made
    /// inside main actor code would crash there.
    private nonisolated static func requestSpeechPermission() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { done in
            SFSpeechRecognizer.requestAuthorization { done.resume(returning: $0) }
        }
    }

    // MARK: Listening

    func listen(for phrases: [String], isHandsFree: Bool) -> AsyncThrowingStream<Transcript, any Error> {
        cancel()
        let (stream, continuation) = AsyncThrowingStream<Transcript, any Error>.makeStream()
        self.stream = continuation

        // Checked again here, so no path can start a task without it.
        guard let recognizer, recognizer.supportsOnDeviceRecognition else {
            end(throwing: .notOnDevice)
            return stream
        }
        do { try activateSession(isHandsFree: isHandsFree) } catch {
            end(throwing: .stopped)
            return stream
        }
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            end(throwing: .noMicrophone)
            return stream
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.contextualStrings = phrases
        request.taskHint = .dictation
        self.request = request

        Self.connect(input, format, to: request)
        task = Self.recognize(request, with: recognizer, into: continuation)
        watchForInterruptions()
        do {
            engine.prepare()
            try engine.start()
        } catch {
            end(throwing: .stopped)
        }
        return stream
    }

    func finish() {
        stopMicrophone()
        request?.endAudio()
    }

    func cancel() { end(throwing: nil) }

    func release() {
        guard isActive else { return }
        isActive = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func end(throwing problem: ListenProblem?) {
        stopMicrophone()
        task?.cancel()
        task = nil
        request = nil
        stream?.finish(throwing: problem)
        stream = nil
    }

    private func stopMicrophone() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        guard engine.isRunning || request != nil else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
    }

    /// A phone call, or a headset connecting, stops the microphone. Say so rather than sit there
    /// looking as if the app is listening.
    private func watchForInterruptions() {
        let names = [AVAudioSession.interruptionNotification, .AVAudioEngineConfigurationChange]
        observers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.end(throwing: .stopped) }
            }
        }
    }

    // MARK: Callbacks from other threads

    private nonisolated static func connect(
        _ input: AVAudioInputNode, _ format: AVAudioFormat, to request: SFSpeechAudioBufferRecognitionRequest
    ) {
        // `append` is made to be called from the audio thread, which Swift cannot check.
        nonisolated(unsafe) let request = request
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in request.append(buffer) }
    }

    private nonisolated static func recognize(
        _ request: SFSpeechAudioBufferRecognitionRequest, with recognizer: SFSpeechRecognizer,
        into stream: AsyncThrowingStream<Transcript, any Error>.Continuation
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            if let result {
                stream.yield(Transcript(text: result.bestTranscription.formattedString, isFinal: result.isFinal))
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
