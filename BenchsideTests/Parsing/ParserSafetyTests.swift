import Lexicon
import Testing

@testable import Benchside

/// Rules that must hold for every phrase, checked by changing the fixtures.
@Suite struct ParserSafetyTests {
    let parser: IntentParser

    init() throws {
        parser = IntentParser(lexicon: try LabLexicon.bundled())
    }

    /// Nothing inside a note is ever acted on, and its words are kept as they were.
    @Test(arguments: IntentParserTests.phrases.filter { $0.intent != "note" && !$0.phrase.isEmpty })
    func aNoteIsOnlyANote(fixture: PhraseFixture) {
        #expect(parser.parse("note, \(fixture.phrase)").intent == .note(fixture.phrase))
    }

    @Test(arguments: IntentParserTests.phrases.filter { ["startTimer", "startNamedTimer", "startProtocol", "calculate"].contains($0.intent) })
    func dontMeansDont(fixture: PhraseFixture) {
        let result = parser.parse("don't \(fixture.phrase)")
        #expect(result.intent == .unrecognized("don't \(fixture.phrase)"))
    }

    /// An extra number means that something was misunderstood, so the app has to ask.
    @Test(arguments: IntentParserTests.phrases.filter { ["startTimer", "startNamedTimer", "calculate"].contains($0.intent) })
    func aStrayNumberIsNeverIgnored(fixture: PhraseFixture) {
        let result = parser.parse("\(fixture.phrase), 1234567")
        #expect(result.confidence == .low, "\(result)")
    }

    @Test(arguments: IntentParserTests.phrases.filter { $0.intent == "command" })
    func commandsNeedTheWholePhrase(fixture: PhraseFixture) {
        let result = parser.parse("\(fixture.phrase) zebra")
        if case .command = result.intent { Issue.record("\(result)") }
    }

    /// Recognizers do not always add punctuation or a capital letter.
    @Test(arguments: IntentParserTests.phrases.filter { $0.intent == "command" })
    func commandsIgnoreCaseAndPunctuation(fixture: PhraseFixture) {
        #expect(parser.parse(fixture.phrase.uppercased() + ".").intent == parser.parse(fixture.phrase).intent)
    }

    @Test(arguments: [
        "🧪", "....", "%", "/", "1:", ":4", "-", "to the", "10 to the", "point", "OD", "per", "5 per", "a", "a half",
        "how much", "how much 5", "one one one one", "99999999999999999999999", "1e999 timer", "start a 1e300 hour timer",
        "remind me at 99 to x", "every", "remind me every zero minutes to x", "split 1:0 5 mL into 6 mL",
        "serial dilution 1e300 wells", "0 cycles 95 for 5 seconds", "start a", "no", "note:", "95 for",
    ])
    func oddInputNeverCrashes(text: String) {
        let result = parser.parse(text)
        if case .calculate(let request) = result.intent { _ = try? request.inputs?.run() }
        #expect(result.transcript == text)
    }
}
