import AVFAudio

/// Says text with the best voice there is, or the one chosen in Settings: one of Erlen's own, or one of
/// the phone's.
@MainActor final class SpeechReader: NSObject, Speaking {
    private let synthesizer = AVSpeechSynthesizer()
    private let voices: VoiceCatalog
    private let natural: NaturalSpeaker
    private var current: (id: ObjectIdentifier, done: CheckedContinuation<Void, Never>)?
    /// The line that one of Erlen's own voices is saying for this reader. Others share that speaker.
    private var naturalLine: UUID?

    init(voices: VoiceCatalog, natural: NaturalSpeaker = .shared) {
        self.voices = voices
        self.natural = natural
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String) async {
        stop()
        if let voice = voices.current.flatMap({ NaturalVoice(rawValue: $0.id) }) {
            let line = UUID()
            naturalLine = line
            let isDone = await natural.speak(text, in: voice)
            // Stopped, or a newer line has started.
            guard naturalLine == line else { return }
            naturalLine = nil
            // If it went wrong, a phone voice says all of it. A line must not end before its number.
            if isDone { return }
        }
        await speakWithPhone(text)
    }

    func getReady() {
        if let voice = voices.current.flatMap({ NaturalVoice(rawValue: $0.id) }) { natural.getReady(for: voice) }
    }

    private func speakWithPhone(_ text: String) async {
        let utterance = AVSpeechUtterance(string: text)
        // A voice can be deleted in Settings at any time, so there is always a fallback.
        utterance.voice = voices.phoneVoice.flatMap { AVSpeechSynthesisVoice(identifier: $0.id) }
            ?? AVSpeechSynthesisVoice(language: "en-US")
        // Numbers need a moment to land, so this is a touch slower than normal.
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.96
        // A continuation turns the delegate callback into something that can be awaited. It has
        // to be resumed exactly once, which is why `finish` clears it first.
        await withCheckedContinuation { done in
            current = (ObjectIdentifier(utterance), done)
            synthesizer.speak(utterance)
        }
    }

    func stop() {
        if naturalLine != nil {
            naturalLine = nil
            natural.stop()
        }
        guard let current else { return }
        synthesizer.stopSpeaking(at: .immediate)
        finish(current.id)
    }

    private func finish(_ id: ObjectIdentifier) {
        guard let current, current.id == id else { return }
        self.current = nil
        current.done.resume()
    }
}

extension SpeechReader: AVSpeechSynthesizerDelegate {
    // The system may call these on any thread, so each one hops to the main actor with only an
    // identifier, which is safe to pass between threads.
    nonisolated func speechSynthesizer(_: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in finish(id) }
    }

    nonisolated func speechSynthesizer(_: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in finish(id) }
    }
}
