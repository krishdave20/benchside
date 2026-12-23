import Lexicon
import Testing

@testable import Benchside

/// Choosing between guesses at the same sound.
@Suite struct GuessPickerTests {
    let parser: IntentParser

    init() throws { parser = IntentParser(lexicon: try LabLexicon.bundled()) }

    @Test func aGuessThatMakesSenseWins() {
        let pick = parser.pick(from: ["how much one hundred exam for ten meals", "how much 100x amp for 10 mils"])
        #expect(pick?.text == "how much 100x amp for 10 mils")
    }

    @Test func equalGuessesWithDifferentNumbersNeedAYes() {
        let pick = parser.pick(from: ["how much 100x amp for 15 mL", "how much 100x amp for 50 mL"])
        #expect(pick == .init(text: "how much 100x amp for 15 mL", isContested: true))
    }

    @Test func theSameRequestInOtherWordsIsNotContested() {
        let pick = parser.pick(from: ["how much 100x amp for ten mils", "how much 100x amp for 10 mL"])
        #expect(pick?.isContested == false)
    }

    /// An answer to a question is only a number, which is no request on its own.
    @Test func aBareNumberIsContestedByAnother() {
        #expect(parser.pick(from: ["fifteen mils", "fifty mils"])?.isContested == true)
        #expect(parser.pick(from: ["fifteen mils", "15 mils"])?.isContested == false)
    }

    /// A later guess must never turn a no into a yes, or the other way round.
    @Test(arguments: [["no", "yes"], ["yes", "no"], ["cancel", "how much 100x amp for 10 mL"]])
    func commandsKeepTheFirstGuess(_ guesses: [String]) {
        #expect(parser.pick(from: guesses) == .init(text: guesses[0], isContested: false))
    }

    @Test func nothingHeardIsNothingPicked() {
        #expect(parser.pick(from: []) == nil)
    }

    // MARK: Sentences

    @Test func sentencesChangeOnePieceAtATimeFirst() {
        var guesses = GuessSentences()
        guesses.add(["how much ", "how such"])
        guesses.add([""])
        guesses.add(["amp", "am"])
        #expect(guesses.sentences() == ["how much amp", "how such amp", "how much am", "how such am"])
        #expect(guesses.sentences(limit: 2).count == 2)
    }

    @Test func bothModelsTakeTurns() {
        var heard = HeardByBoth()
        heard.add(["ten meals", "ten mils"], isSettled: true, to: .dictation)
        heard.add(["10 mils"], isSettled: true, to: .speech)
        let transcript = heard.transcript(isFinal: true, hasName: false)
        #expect(transcript.text == "ten meals")
        #expect(transcript.guesses == ["ten meals", "10 mils", "ten mils"])
    }
}
