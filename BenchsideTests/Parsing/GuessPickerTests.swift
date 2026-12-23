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
        #expect(transcript.readings == [["ten meals", "ten mils"], ["10 mils"]])
        #expect(parser.pick(fromEach: transcript.readings) == .init(text: "ten meals", isContested: true))
    }

    // MARK: Two recognizers

    @Test func whatBothUnderstoodGoesAhead() {
        let pick = parser.pick(fromEach: [
            ["how much hundred exam for 10 mils", "how much hundred x amp for 10 mils"], ["how much 100x amp for ten mL"],
        ])
        #expect(pick?.isContested == false)
        #expect(pick.map { parser.parse($0.text).intent } == parser.parse("how much 100x amp for 10 mL").intent)
    }

    @Test(arguments: [
        (["start a five minute timer for the spin"], ["start a five minute timer for the skin"]),
        (["note the pellet was loose"], ["note the pallet was loose"]),
        (["how much 100x amp for 10 mL"], ["how much hundred extra mils"]),
        (["next"], ["text"]), (["yes"], ["yet"]),
    ])
    func whatOnlyOneUnderstoodIsAsked(first: [String], second: [String]) {
        #expect(parser.pick(fromEach: [first, second])?.isContested == true)
    }

    /// Both can make the same mistake.
    @Test(arguments: ["how much 100x for 60 mL", "start a 90 second timer for the heat shop", "start a one hour timer for the location"])
    func whatSoundsOffIsAskedEvenIfBothAgree(said: String) {
        #expect(parser.pick(fromEach: [[said], [said]])?.isContested == true)
    }

    @Test func theirOwnNamesAreKnown() {
        let said = "start a ten minute timer for the zebra blot"
        #expect(parser.pick(fromEach: [[said], [said]])?.isContested == true)
        #expect(parser.pick(fromEach: [[said], [said]], names: ["Zebra blot"])?.isContested == false)
        let known = "start a 90 second timer for the heat shock"
        #expect(parser.pick(fromEach: [[known], [known]])?.isContested == false)
    }

    @Test func capitalsAndPunctuationAreNoDisagreement() {
        let pick = parser.pick(fromEach: [["note lane three looks smeared"], ["Note lane 3 looks smeared."]])
        #expect(pick?.isContested == false)
    }

    /// Phones with one recognizer, or one that heard nothing.
    @Test func oneAloneIsJudgedAsBefore() {
        #expect(parser.pick(fromEach: [["next"], []]) == .init(text: "next", isContested: false))
        #expect(parser.pick(fromEach: [[], []]) == nil)
    }
}
