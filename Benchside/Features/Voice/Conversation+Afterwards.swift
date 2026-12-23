/// What can still be said about something that is over: "no, fifteen" and "go on".
extension Conversation {
    struct LastDone: Equatable {
        let intent: Intent
        /// False if it can no longer be taken back, such as a note inside a protocol.
        let canReplace: Bool
    }

    /// Call after a timer or a note was made. Anything else is not something to correct.
    mutating func remember(_ intent: Intent, canReplace: Bool) {
        switch intent {
        // A reminder is a timer with a name.
        case .remind(let reminder):
            guard case .after(let time) = reminder.when else { return lastDone = LastDone(intent: intent, canReplace: false) }
            lastDone = LastDone(intent: .startNamedTimer(name: reminder.text, duration: time), canReplace: canReplace)
        case .startNamedTimer, .startTimer, .note, .jot: lastDone = LastDone(intent: intent, canReplace: canReplace)
        default: break
        }
    }

    /// "No, fifteen" right after a timer is about the timer, never about an older calculation.
    /// It is read back, because the first one is already running. False if there is nothing here
    /// to correct.
    mutating func replaceLastDone(with text: String) -> Bool {
        guard let lastDone else { return false }
        guard lastDone.canReplace else {
            phase = .notice(.nothingToCorrect)
            return true
        }
        switch lastDone.intent {
        case .startNamedTimer(let name, let old?):
            if let time = time(in: text) ?? time(in: text, like: old) {
                let timer = Intent.startNamedTimer(name: name, duration: time)
                phase = .suggested(Suggestion(intent: timer, issues: [.assumedCorrection]))
            } else {
                phase = .askingTime(name: name, wasUnclear: true)
            }
        case .note: phase = .askingNote
        case .jot(let kind, _): ask(for: kind)
        default:
            phase = .notice(.nothingToCorrect)
            return true
        }
        isReplacing = true
        return true
    }

    /// "Fifteen minutes". Nil if that is not clearly a time.
    func time(in text: String) -> TimeSpan? {
        let parsed = parser.parse("set a timer for \(text)")
        guard parsed.confidence == .high, case .startNamedTimer(nil, let time?) = parsed.intent else { return nil }
        return time
    }

    /// A bare "fifteen" takes the unit of the time it corrects. Only for something that is read
    /// back, since the unit was not said.
    func time(in text: String, like old: TimeSpan) -> TimeSpan? {
        let parsed = parser.parse("set a timer for \(text)")
        guard case .startNamedTimer(nil, nil) = parsed.intent, parsed.issues.count == 1,
            case .missingUnit(let number)? = parsed.issues.first, number > 0
        else { return nil }
        let seconds = old.value(in: .seconds)
        func isWhole(_ unit: Double) -> Bool { seconds >= unit && seconds.truncatingRemainder(dividingBy: unit) == 0 }
        return TimeSpan(number, isWhole(3600) ? .hours : isWhole(60) ? .minutes : .seconds)
    }

    /// Says the next part of a long answer. Without one, "go on" is about a paused timer.
    mutating func goOn() {
        guard case .done(var reply) = phase, let next = reply.rest.first else { return phase = .ready(.command(.resume)) }
        reply.spoken = next
        reply.rest.removeFirst()
        phase = .done(reply)
    }
}
