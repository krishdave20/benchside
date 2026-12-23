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
        // A reminder with a time of day is kept by the feature for things, and has no kind there.
        if case .thing(let request) = intent, request.kind == nil, request.action == .make {} else { lastReminder = nil }
        if case .lookUp = intent {} else { lastLookUp = nil }
        switch intent {
        // A reminder is a timer with a name.
        case .remind(let reminder):
            guard case .after(let time) = reminder.when else { return lastDone = LastDone(intent: intent, canReplace: false) }
            lastDone = LastDone(intent: .startNamedTimer(name: reminder.text, duration: time), canReplace: canReplace)
        case .startNamedTimer, .startTimer, .note, .jot, .thing: lastDone = LastDone(intent: intent, canReplace: canReplace)
        default: lastDone = LastDone(intent: intent, canReplace: false)
        }
    }

    /// "No, fifteen" right after a timer is about the timer, never about an older calculation.
    /// The new one takes the place of the first. False if there is nothing here to correct.
    mutating func replaceLastDone(with text: String) -> Bool {
        guard let lastDone else { return false }
        guard lastDone.canReplace else {
            phase = .notice(.nothingToCorrect)
            return true
        }
        switch lastDone.intent {
        case .startNamedTimer(let name, .some):
            if let time = time(in: text) ?? bareTime(in: text) {
                phase = .ready(.startNamedTimer(name: name, duration: time))
            } else {
                phase = .askingTime(name: name, wasUnclear: true)
            }
        case .note: phase = .askingNote
        case .jot(let kind, _): ask(for: kind)
        case .thing(let request):
            guard let new = parser.things.correct(request, with: text) else {
                phase = .notice(.sayAgain([]))
                return true
            }
            phase = .thing(.plan(new))
        default:
            phase = .notice(.nothingToCorrect)
            return true
        }
        isReplacing = true
        return true
    }

    /// "PM", "no, six pm" and "make it seven", right after a reminder. Nil if it is about something else.
    func newReminder(from transcript: String) -> Reminder? {
        guard let old = lastReminder, case .at(let clock, let day)? = old.when else { return nil }
        let isCorrection = if case .correct = parser.parse(transcript).intent { true } else { false }
        var words = Instead.request(in: transcript) ?? transcript
        if case .correct(let text) = parser.parse(words).intent { words = text }
        words = Utterance(words).trimmed.map(\.text).joined(separator: " ").lowercased()
        if words.hasPrefix("at ") { words.removeFirst(3) }
        let period: ClockTime.Period? = switch words.filter(\.isLetter) {
        case "am", "inthemorning", "morning": .am
        case "pm", "intheafternoon", "afternoon", "intheevening", "evening", "tonight": .pm
        default: nil
        }
        if let period, !words.contains(where: \.isNumber) {
            guard clock.hour <= 12 else { return nil }
            return Reminder(text: old.text, when: .at(ClockTime(hour: clock.hour, minute: clock.minute, period: period), day: day))
        }
        guard case .remind(let new) = parser.parse("remind me to \(old.text) at \(words)").intent, new.text == old.text,
            case .at(let time, let newDay)? = new.when, isCorrection || time.period != nil
        else { return nil }
        return Reminder(text: old.text, when: .at(time, day: newDay ?? day))
    }

    /// The number in a timer that has no unit. Nil if anything else is unclear too.
    static func unitless(_ parsed: ParsedIntent) -> Double? {
        guard case .startNamedTimer(_, nil) = parsed.intent, parsed.issues.count == 1, case .missingUnit(let number)? = parsed.issues.first,
            number > 0
        else { return nil }
        return number
    }

    /// "Minutes, obviously". Nil if a number was said as well.
    static func onlyUnit(in text: String) -> TimeSpan.Unit? {
        let tokens = Utterance(text).tokens
        guard tokens.count <= 3, !tokens.contains(where: \.isNumber) else { return nil }
        let units = tokens.compactMap(UnitReader.time)
        return units.count == 1 ? units[0] : nil
    }

    /// "Nope, set a five minute timer". Nil unless what follows the "no" is a clear request of its own.
    /// A bare "no, fifteen" is a correction, which has its own rules.
    func instead(_ transcript: String) -> ParsedIntent? {
        guard let request = Instead.request(in: transcript) else { return nil }
        let parsed = parser.parse(request)
        guard parsed.confidence == .high else { return nil }
        return switch parsed.intent {
        case .correct, .unrecognized, .command(.confirm), .command(.reject), .command(.gotIt), .command(.goOn): nil
        default: parsed
        }
    }

    /// The new one takes the place of the last one if they are the same kind of thing, such as two
    /// timers. Otherwise the last one stays, because "no" can also just mean "not yet".
    mutating func doInstead(_ new: ParsedIntent) {
        let replaces = !isWaiting && lastDone.map { $0.canReplace && Self.isSameKind($0.intent, new.intent) } ?? false
        if case .command(.undo) = new.intent, isWaiting { return cancel() }
        begin(new)
        guard replaces else { return }
        switch phase {
        case .ready, .thing(.plan): isReplacing = true
        default: break
        }
    }

    private static func isSameKind(_ a: Intent, _ b: Intent) -> Bool {
        switch (a, b) {
        case (.startNamedTimer, .startNamedTimer), (.startNamedTimer, .startTimer), (.startTimer, .startNamedTimer),
            (.startTimer, .startTimer), (.note, .note): true
        case (.jot(let a, _), .jot(let b, _)): a == b
        case (.thing(let a), .thing(let b)): a.action == b.action && a.kind == b.kind
        default: false
        }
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
