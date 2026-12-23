/// What can still be said about something that is over: "no, fifteen" and "go on".
extension Conversation {
    struct LastDone: Equatable {
        let intent: Intent
        /// False if it can no longer be taken back, such as a note inside a protocol.
        let canReplace: Bool
    }

    /// Call after anything was done. Only a timer or a note can be corrected, but the rest counts as
    /// well: after it, "no, three" is no longer about an older timer or calculation.
    mutating func remember(_ intent: Intent, canReplace: Bool) {
        switch intent {
        // A reminder is a timer with a name.
        case .remind(let reminder):
            guard case .after(let time) = reminder.when else { return lastDone = LastDone(intent: intent, canReplace: false) }
            lastDone = LastDone(intent: .startNamedTimer(name: reminder.text, duration: time), canReplace: canReplace)
        case .startNamedTimer, .startTimer, .note, .jot: lastDone = LastDone(intent: intent, canReplace: canReplace)
        default: lastDone = LastDone(intent: intent, canReplace: false)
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
        case .startNamedTimer(let name, .some):
            if let time = time(in: text) ?? bareTime(in: text) {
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

    /// A bare "fifteen" is in minutes, unless only hours or only seconds were said before. Only
    /// for something that is read back, since the unit was not said.
    func bareTime(in text: String) -> TimeSpan? {
        let parsed = parser.parse("set a timer for \(text)")
        guard case .startNamedTimer(nil, nil) = parsed.intent, parsed.issues.count == 1,
            case .missingUnit(let number)? = parsed.issues.first, number > 0
        else { return nil }
        return TimeSpan(number, timeUnit)
    }

    /// Nil if no time was said. "An hour and ten minutes" counts as minutes.
    static func timeUnit(in text: String) -> TimeSpan.Unit? {
        let units = Set(Utterance(text).tokens.compactMap(UnitReader.time))
        return units.count > 1 ? .minutes : units.first
    }

    /// Says the next part of a long answer. Without one, "go on" is about a paused timer.
    mutating func goOn() {
        guard case .done(var reply) = phase, let next = reply.rest.first else { return phase = .ready(.command(.resume)) }
        reply.spoken = next
        reply.rest.removeFirst()
        phase = .done(reply)
    }
}
