/// What someone asked for. The app gets one of these inside a `ParsedIntent`.
enum Intent: Hashable, Sendable {
    /// A program with temperatures and cycles, such as a PCR.
    case startTimer(TimerProgram)
    /// `name` is lower case without "the" or "timer". `duration` is nil if it has to be asked for.
    case startNamedTimer(name: String?, duration: TimeSpan?)
    case calculate(CalculationRequest)
    /// The words after "note" or "remember that", exactly as the recognizer wrote them. Empty if
    /// only the opening was said, as in "remember this", so the note is still to come.
    case note(String)
    /// The words after "no, make that". The app applies them to the last entry.
    case correct(String)
    case command(RunCommand)
    /// The spoken name. The app looks it up in the saved protocols.
    case startProtocol(name: String)
    /// Nil means the only running timer, or all of them.
    case timeLeft(name: String?)
    case stopTimer(name: String?)
    case remind(Reminder)
    /// Something the person keeps, such as a bottle or a location.
    case thing(ThingRequest)
    /// Run the last calculation again for a different volume.
    case repeatCalculation(volume: Volume)
    /// Nothing matched. Holds the original text.
    case unrecognized(String)
}

/// Short commands. They match whole phrases only, so "next time" never moves a protocol on.
enum RunCommand: String, Codable, Sendable, CaseIterable {
    case next, back, repeatStep, skip, pause, resume, redo
    /// "I didn't do that", about a step marked done by mistake.
    case reopen
    /// The step on screen: read all of it, say how long it takes, start its timer.
    case readStep, stepTime, stepTimer
    case finishRun
    /// "Not now": no more speaking up in this session.
    case quiet
    /// "Got it": heard, and nothing else to do.
    case gotIt
    /// The next part of a long answer. With none left it means `resume`.
    case goOn
    /// The tally counter: add one, or take the last action back.
    case count, undo
    case whereWasI, whatsNext, holdPlace, lastEntry, finishTime, wentWrong
    /// Answers to a question from the app.
    case confirm, reject, cancel
}

struct Reminder: Hashable, Sendable {
    enum When: Hashable, Sendable {
        case after(TimeSpan)
        /// `day` is nil if it was not said, which means the next time the clock shows this.
        case at(ClockTime, day: Day?)
        case every(TimeSpan, times: Int?)
    }

    enum Day: String, Hashable, Sendable {
        case today, tomorrow
    }

    let text: String
    /// Nil if it has to be asked for.
    let when: When?
}

struct ClockTime: Hashable, Sendable {
    enum Period: String, Hashable, Sendable {
        case am, pm
    }

    /// As spoken: "3:30 pm" has hour 3, and "15:30" has hour 15 and no period.
    let hour: Int
    let minute: Int
    /// Nil on a 24 hour time. Also nil with `ambiguousTime`, when it has to be asked for.
    let period: Period?
}
