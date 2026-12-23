import Foundation
import Lexicon

/// Turns a transcript into an `Intent`. Make one and keep it. It holds no state, so it can be
/// used from any thread.
///
/// What the app can rely on:
/// - `parse` always returns a result. If nothing matches, the intent is `.unrecognized`.
/// - A `.high` result accounts for every number that was said.
/// - A calculation can run only when `request.inputs` is not nil. Otherwise `request.missing`
///   says what to ask for, and the confidence is `.low`.
struct IntentParser: Sendable {
    let lexicon: LabLexicon
    private let scanner: Scanner
    /// "Yesterday" depends on the day, so the caller supplies it. Everything else stays pure.
    private let today: @Sendable () -> CalendarDay
    private let firstWeekday: Int
    let lookUps: LookUpRules

    init(
        lexicon: LabLexicon, today: @escaping @Sendable () -> CalendarDay = { .today },
        firstWeekday: Int = Calendar.current.firstWeekday, isInBook: @escaping @Sendable (String) -> Bool = { _ in false }
    ) {
        self.lexicon = lexicon
        self.today = today
        self.firstWeekday = firstWeekday
        lookUps = LookUpRules(isInBook: isInBook)
        scanner = Scanner(units: UnitReader(lexicon: lexicon))
    }

    func parse(_ transcript: String) -> ParsedIntent {
        let utterance = Utterance(transcript)
        let result = route(utterance)
        return ParsedIntent(
            intent: result?.intent ?? .unrecognized(transcript), issues: result?.issues ?? [],
            transcript: transcript)
    }

    /// The order matters. Notes come first, so that nothing inside a note is ever acted on.
    private func route(_ utterance: Utterance) -> Utterance.Result? {
        guard !utterance.tokens.isEmpty else { return nil }
        if let command = CommandRules.parse(utterance) { return command }
        if let found = DayRules.parse(utterance) ?? Page.parse(utterance) { return found }
        // "Remind me to ask my PI about the gel at 3 pm" has to ring. Without a time it is a question.
        if utterance.starts(with: "remind me"), let reminder = ReminderRules(scanner: scanner).parse(utterance),
            case .remind(let found) = reminder.intent, found.when != nil
        {
            return reminder
        }
        if let jot = JotRules.parse(utterance) { return jot }
        if let note = NoteRules.note(utterance) { return note }
        if let correction = NoteRules.correction(utterance, lexicon) { return correction }
        if let reminder = ReminderRules(scanner: scanner).parse(utterance) { return reminder }
        // "Don't start the timer" must not start one.
        let negations: Set = ["don't", "dont", "didn't", "never", "not", "shouldn't", "won't", "can't"]
        if utterance.words.contains(where: negations.contains) { return nil }

        if let fact = lookUps.fact(utterance) { return fact }
        var utterance = utterance
        var elements = scanner.elements(utterance.trimmed)
        if let same = withSameUnit(utterance, elements) {
            utterance = same
            elements = scanner.elements(same.trimmed)
        }
        let timers = TimerRules(lexicon: lexicon)
        if let found = timers.timeLeft(utterance) ?? timers.stop(utterance) ?? timers.pause(utterance) { return found }
        if let found = repeatCalculation(utterance, elements) ?? TimerPairRules.parse(utterance, elements) { return found }
        if let found = ProgramRules().parse(utterance, elements) ?? timers.start(utterance, elements) { return found }
        if let found = timers.startProtocol(utterance, elements) ?? things.parse(utterance) { return found }
        return CalculationRules(lexicon: lexicon).parse(utterance, elements) ?? lookUps.general(utterance)
    }

    /// "100 micromolar to 10" is to 10 micromolar.
    private func withSameUnit(_ utterance: Utterance, _ elements: [Element]) -> Utterance? {
        let tokens = utterance.trimmed
        for index in elements.indices.dropLast(2) {
            guard let from = elements[index].measurement, elements[index + 1].text == "to", elements[index + 2].number != nil,
                from.candidates.contains(where: {
                    switch $0 { case .massConcentration, .molarConcentration, .foldConcentration, .percent: true; default: false }
                })
            else { continue }
            let end = tokens[elements[index + 2].tokens.upperBound - 1].range.upperBound
            let text = utterance.transcript
            return Utterance("\(text[..<end]) \(from.unit)\(text[end...])")
        }
        return nil
    }

    var things: ThingRules {
        ThingRules(scanner: scanner, days: DayReader(today: today(), firstWeekday: firstWeekday))
    }

    private func repeatCalculation(_ utterance: Utterance, _ elements: [Element]) -> Utterance.Result? {
        let openings = [
            "repeat the last calculation", "repeat last calculation", "repeat that calculation",
            "repeat the calculation", "same again", "same calculation", "same thing", "do that again", "repeat that",
            "now do that for", "do that for", "do the same for", "now do it for", "same for", "and for", "now for", "what about", "how about",
        ]
        guard let opening = openings.first(where: utterance.starts) else { return nil }
        var draft = CalculationDraft(.dilution, elements)
        guard let volume = draft.volumes().first else { return nil }
        // "What about 50 mL of EDTA" is about something else than the last answer.
        let expected = Set(opening.split(separator: " ").map(String.init) + ["for", "of", "that", "it", "with", "in", "a", "now", "instead", "then"])
        guard elements.indices.allSatisfy({ $0 == volume.index || !elements[$0].isWord || expected.contains(elements[$0].text) }) else { return nil }
        draft.setVolume(.finalVolume, volume)
        let unused = elements.indices.filter { !elements[$0].isWord && $0 != volume.index }
        return (
            .repeatCalculation(volume: volume.value),
            draft.issues + unused.map { .unusedNumber(elements[$0].text) }
        )
    }
}
