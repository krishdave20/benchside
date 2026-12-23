import Foundation

/// Doing what was understood. Everything that is not a calculation goes through here.
extension VoiceFlow {
    /// Goes on until there is something to show, say or ask.
    func doWhatWasAsked() {
        while true {
            switch conversation.phase {
            case .ready(.command(.undo)): conversation.finish(takeBack())
            case .ready(let intent):
                undo = nil
                conversation.finish(carryOut?(intent))
            case .thing(.plan(let request)): conversation.take(things?.plan(request), for: request)
            case .thing(.act(let request)):
                undo = nil
                conversation.finishThing(act(on: request))
            case .answered:
                // "Scratch that" is about the last thing that happened, and a sum has no undo.
                undo = nil
                return
            default: return
            }
        }
    }

    private func act(on request: ThingRequest) -> Conversation.Reply {
        do {
            guard let outcome = try things?.carryOut(request) else { return .init(Copy.text("kept.changed")) }
            undo = outcome.undo
            if request.action == .open { outcome.open?() }
            return .init(outcome.message, spoken: outcome.spoken)
        } catch {
            return .init(Copy.text("kept.changed"))
        }
    }

    private func takeBack() -> Conversation.Reply? {
        guard let undo else { return nil }
        self.undo = nil
        undo()
        return .init(Copy.text("kept.undone"))
    }

    /// One of the buttons under "which one?".
    func pick(_ choice: ThingRequest.Choice) { press { $0.pick(choice) } }
}
