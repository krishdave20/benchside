import AVFoundation
import Speech

/// The microphone and the phone's audio session, shared by both recognizers.
@MainActor final class Microphone {
    /// A new one each time. An old one can keep the format from before he spoke, and tells about changes
    /// that are over, which would stop the listening that has just begun.
    private var engine = AVAudioEngine()
    private var isActive = false
    private var isTapped = false
    private var observers: [any NSObjectProtocol] = []

    static var hasToAskPermission: Bool {
        AVAudioApplication.shared.recordPermission == .undetermined
            || SFSpeechRecognizer.authorizationStatus() == .notDetermined
    }

    static func askPermission() async -> ListenProblem? {
        guard await AVAudioApplication.requestRecordPermission() else { return .microphoneOff }
        return switch await requestSpeechPermission() {
        case .authorized: nil
        case .restricted: .restricted
        default: .speechOff
        }
    }

    /// `nonisolated` matters. The system calls back on a background thread, and a closure made
    /// inside main actor code would crash there.
    private nonisolated static func requestSpeechPermission() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { done in
            SFSpeechRecognizer.requestAuthorization { done.resume(returning: $0) }
        }
    }

    /// Opens the microphone. `connect` gets its format and returns what to do with each piece of
    /// sound, which runs on the audio thread. `onInterruption` is called at most a few times.
    func start(
        isHandsFree: Bool, onInterruption: @escaping @MainActor () -> Void,
        connect: (AVAudioFormat) throws(ListenProblem) -> @Sendable (AVAudioPCMBuffer) -> Void
    ) throws(ListenProblem) {
        do { try activateSession(isHandsFree: isHandsFree) } catch { throw .stopped }
        engine = AVAudioEngine()
        let format = engine.inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw .noMicrophone }
        Self.tap(engine.inputNode, format, try connect(format))
        isTapped = true
        watchForInterruptions(onInterruption)
        do {
            engine.prepare()
            try engine.start()
        } catch { throw .stopped }
    }

    func stop() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        guard isTapped else { return }
        isTapped = false
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
    }

    /// Gives the audio hardware back, so music can resume.
    func release() {
        guard isActive else { return }
        isActive = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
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

    /// `nonisolated` for the same reason as above: the audio thread calls this closure.
    private nonisolated static func tap(
        _ input: AVAudioInputNode, _ format: AVAudioFormat, _ use: @escaping @Sendable (AVAudioPCMBuffer) -> Void
    ) {
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in use(buffer) }
    }

    /// A phone call, or a headset connecting, stops the microphone. Say so rather than sit there
    /// looking as if the app is listening.
    private func watchForInterruptions(_ action: @escaping @MainActor () -> Void) {
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { note in
                // The end of a call is no reason to stop.
                let kind = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                guard kind != AVAudioSession.InterruptionType.ended.rawValue else { return }
                MainActor.assumeIsolated { action() }
            },
            center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { _ in
                MainActor.assumeIsolated { action() }
            },
        ]
    }
}
