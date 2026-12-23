import Foundation

/// Doing what was understood. Everything that is not a calculation goes through here.
extension VoiceFlow {
    /// Goes on until there is something to show, say or ask.
    func doWhatWasAsked() {
        while true {
            switch conversation.phase {
            case .ready(.command(.undo)): takeBack()
            case .ready(.command(.quiet)):
                quiet?()
                conversation.finish(.init(Copy.text("speaksUp.quiet")))
            case .ready(let intent): carryOut(intent)
            case .thing(.plan(let request)):
                // The wrong one goes first, because it may have the only free spot.
                if conversation.isReplacing {
                    conversation.isReplacing = false
                    _ = replaceable?()
                }
                conversation.take(things?.plan(request), for: request)
            case .thing(.act(let request)):
                undo = nil
                let reply = act(on: request)
                conversation.finishThing(reply, canUndo: undo != nil)
                if let undo { replaceable = undo }
            case .answered(let answer):
                // "Scratch that" is about the last thing that happened, and a sum has no undo.
                undo = nil
                if toldAnswer != answer { didAnswer?(answer) }
                toldAnswer = answer
                return
            default:
                toldAnswer = nil
                return
            }
        }
    }

    private func act(on request: ThingRequest) -> Conversation.Reply {
        do {
            guard let outcome = try things?.carryOut(request) else { return .init(Copy.text("kept.changed")) }
            if let takeBack = outcome.undo {
                undo = {
                    takeBack()
                    return Conversation.Reply(Copy.text("kept.undone"))
                }
            }
            if request.action == .open { outcome.open?() }
            var reply = Conversation.Reply(outcome.message, spoken: outcome.spoken)
            reply.offer = outcome.offer
            return reply
        } catch {
            return .init(Copy.text("kept.changed"))
        }
    }

    private func carryOut(_ intent: Intent) {
        if let request = TimerRequest(intent)?.thing { return conversation.phase = .thing(.plan(request)) }
        // The old one goes only once the new one is there.
        let replaced = conversation.isReplacing ? replaceable : nil
        switch guide?.carryOut(intent, isAgreed: conversation.isAgreed) {
        case .said(let reply, let takeBack):
            undo = takeBack
            conversation.finish(reply)
            conversation.remember(intent, canReplace: false)
            _ = replaced?()
        case .ask(let command): conversation.askFirst(command)
        case .open(let request):
            let isReplacing = conversation.isReplacing
            conversation.phase = .thing(.plan(request))
            conversation.isReplacing = isReplacing
            if case .remind(let reminder) = intent { conversation.lastReminder = reminder }
        case .work(let request): conversation.workOut(request)
        case nil:
            let reply = carryOut?(intent).map { withGap($0, for: intent) }
            undo = reply == nil ? nil : takeBackLast?()
            conversation.finish(reply)
            guard reply != nil else { return }
            conversation.remember(intent, canReplace: undo != nil)
            if let undo { replaceable = undo }
            _ = replaced?()
        }
    }

    private func takeBack() {
        if let undo {
            self.undo = nil
            conversation.lastDone = nil
            conversation.finish(undo())
        } else if case .ask(let command) = guide?.undo() {
            // The step may have been marked by a tap long ago, so this asks.
            conversation.askFirst(command)
        } else {
            conversation.finish(nil)
        }
    }

    /// One of the buttons for what it could have been. A tap is the person's own.
    func choose(_ index: Int) {
        wasCalled = false
        press { $0.choose(index) }
    }

    /// One of the buttons under "which one?".
    func pick(_ choice: ThingRequest.Choice) { press { $0.pick(choice) } }
}
