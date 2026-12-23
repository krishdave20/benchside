import AVFAudio
import CallKit

/// Where the sound goes, and whether there is a call.
@MainActor final class PhoneSound: SoundWatching {
    private let calls = CXCallObserver()

    /// iOS says "Bluetooth" and not whether that is headphones or a speaker, so a Bluetooth speaker
    /// counts too. The setting says so.
    private static let worn: Set<AVAudioSession.Port> = [.headphones, .bluetoothA2DP, .bluetoothHFP, .bluetoothLE]

    var hasHeadphones: Bool {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        return !outputs.isEmpty && outputs.allSatisfy { Self.worn.contains($0.portType) }
    }

    var isOnCall: Bool { calls.calls.contains { !$0.hasEnded } }

    func begin() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .voicePrompt, options: .duckOthers)
        try? session.setActive(true)
    }

    func end() { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
}
