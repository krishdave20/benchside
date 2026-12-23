/// The result of parsing one transcript.
struct ParsedIntent: Hashable, Sendable {
    let intent: Intent
    /// What the parser assumed, could not use or needs to ask about.
    let issues: [ParseIssue]
    let transcript: String

    /// Worked out from the issues, so it can never disagree with them.
    var confidence: Confidence {
        if case .unrecognized = intent { return .low }
        if case .calculate(let request) = intent, !request.missing.isEmpty { return .low }
        return issues.map(\.confidence).min() ?? .high
    }
}

/// How the app should treat a result.
enum Confidence: String, Comparable, Codable, Sendable {
    /// Something is missing, ambiguous or possibly misheard. Ask. Never act on it.
    case low
    /// Complete, but something was assumed. Read it back and wait for a yes.
    case medium
    /// Every number and word was accounted for. Act, with the usual read-back.
    case high

    private var rank: Int {
        switch self {
        case .low: 0
        case .medium: 1
        case .high: 2
        }
    }

    static func < (a: Confidence, b: Confidence) -> Bool { a.rank < b.rank }
}

enum ParseIssue: Hashable, Sendable {
    // Low confidence: ask.

    /// A unit with several meanings, such as "mikes". The value is not in the request yet.
    case ambiguousUnit(spoken: String, candidates: [RecordedValue])
    /// A number was said that nothing used, so something was probably misunderstood.
    case unusedNumber(String)
    /// A number that needs a unit. In a timer program, seconds are filled in.
    case missingUnit(Double)
    /// More than one reagent was named. The request holds the first.
    case severalReagents([String])
    /// Stock and target cannot be compared, such as mg/mL and mM.
    case mismatchedUnits
    case missingDuration
    case missingTime
    /// Steps were given without a number of cycles. The program holds them once.
    case missingCycles
    /// Outside 0 to 100 °C.
    case implausibleTemperature(Temperature)
    /// A command heard more than once, which may be an echo.
    case repeatedWord(String)

    // Medium confidence: read back and wait for a yes.

    /// A word was read as something that sounds like it. The read-back names both words, so the
    /// person can say yes. Asking them to say it again would only get it misheard again.
    case possibleMishearing(heard: String, meant: String)
    /// Context settled which unit was meant.
    case assumedUnit(spoken: String, RecordedValue)
    /// "One fifty" was taken as 150.
    case assumedNumber(Double)
    /// "1:100" was taken as one part in 100 parts in total, not one part plus 100.
    case assumedDilution(DilutionFactor)
    /// A step was placed before or after the cycles because of its temperature.
    case assumedStage
    /// A duration was said without the word "timer".
    case assumedTimer
    /// Might not be the name of a saved protocol.
    case assumedProtocol
    /// Only "no" and a value were said.
    case assumedCorrection
    /// A clock time without am or pm.
    case ambiguousTime
    case unknownWords([String])
    /// A language model put it in other words. See `RewriteCheck.swift`.
    case reworded

    var confidence: Confidence {
        switch self {
        case .ambiguousUnit, .unusedNumber, .missingUnit, .severalReagents, .mismatchedUnits,
            .missingDuration, .missingTime, .missingCycles, .implausibleTemperature, .repeatedWord:
            .low
        case .possibleMishearing, .assumedUnit, .assumedNumber, .assumedDilution, .assumedStage,
            .assumedTimer, .assumedProtocol, .assumedCorrection, .ambiguousTime, .unknownWords, .reworded:
            .medium
        }
    }
}
