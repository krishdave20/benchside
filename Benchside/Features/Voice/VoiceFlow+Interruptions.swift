import AVFoundation

/// Calls and other apps that take the microphone away.
extension VoiceFlow {
    /// Runs for as long as the app does. A phone call or another app can take the microphone for
    /// longer than the few tries in `waitForName`, and iOS says when it is over.
    func resumeAfterInterruptions() async {
        let notes = NotificationCenter.default.notifications(named: AVAudioSession.interruptionNotification)
            .compactMap { $0.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt }
        for await kind in notes where kind == AVAudioSession.InterruptionType.ended.rawValue {
            resumeWaiting()
        }
    }
}
