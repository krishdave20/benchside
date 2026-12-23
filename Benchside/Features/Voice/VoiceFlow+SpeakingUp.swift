import Foundation

/// Speaking without being asked. `SpeakingRules` decides if and what.
extension VoiceFlow {
    /// Someone is talking to the app, or waits for it, or is being asked something.
    var isBusy: Bool {
        guard activity == .still || activity == .waiting, !isHeld, !showsPermissionIntro else { return true }
        return conversation.isWaiting
    }

    /// The microphone is closed while he speaks, so he cannot take his own words for a command.
    /// Hands-free goes on afterwards. What is on screen stays as it was.
    func speakUp(_ text: String, begin: @escaping @MainActor () -> Bool, end: @escaping @MainActor () -> Void) async {
        guard !isBusy else { return }
        await withCheckedContinuation { done in
            restart(silent: false) { flow in
                if begin(), !Task.isCancelled {
                    flow.spokeUp = (text, .now)
                    flow.activity = .speaking
                    await flow.speaker.speak(text)
                    // The end of a sentence can still be in the room when the microphone opens.
                    if !Task.isCancelled { await flow.wait(.reopen) }
                }
                guard !Task.isCancelled else { return }
                flow.endSpeakingUp()
            }
            // After `restart`, which ends anything that was going on. The task starts later.
            isSpeakingUp = true
            speakingUpEnded = Once {
                end()
                done.resume()
            }
        }
    }

    /// Stops him in the middle of a word, and nothing else.
    func hush() {
        guard isSpeakingUp else { return }
        stopEverything()
        resumeWaiting()
    }

    func endSpeakingUp() {
        isSpeakingUp = false
        let ended = speakingUpEnded
        speakingUpEnded = nil
        ended?.run()
    }
}

/// Something that has to happen exactly once, whichever way it ends.
@MainActor final class Once {
    private var action: (() -> Void)?
    init(_ action: @escaping () -> Void) { self.action = action }
    func run() {
        let action = action
        self.action = nil
        action?()
    }
}
