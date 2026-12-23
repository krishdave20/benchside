import Foundation
import Testing

@testable import Benchside

@Suite struct BookTalkTests {
    private let book: Reference
    private let parser: IntentParser

    init() throws {
        let book = try BookFixture.book()
        self.book = book
        parser = IntentParser(lexicon: try BookFixture.lexicon(), isInBook: { book.has($0) })
    }

    private func ask(_ words: String) -> Conversation.Reply? {
        guard case .lookUp(let question) = parser.parse(words).intent else { return nil }
        return BookTalk(book: book).answer(question)
    }

    /// 22.99 + 35.45, the standard weights rounded as they are printed.
    @Test(arguments: [
        "what's the molecular weight of sodium chloride?", "molar mass of NaCl", "Hey Erlen, what is the formula weight of sodium chloride please",
    ])
    func saltWeighsWhatTheBookSays(words: String) throws {
        let reply = try #require(ask(words))
        #expect(reply.text.contains("58.44") && reply.spoken.contains("58.44"))
        #expect(reply.text.contains("Source:") && !reply.spoken.contains("Source:"))
    }

    @Test func otherFactsAndWords() {
        #expect(ask("what's the symbol for cobalt")?.text.contains("Co") == true)
        #expect(ask("what is the atomic number of cobalt")?.text.contains("27") == true)
        #expect(ask("what is the Avogadro constant") != nil)
    }

    @Test func severalFormsAreNamedWithoutANumber() throws {
        let reply = try #require(ask("what's the molecular weight of kanamycin"))
        #expect(reply.text.contains("sulfate") && !reply.text.contains("g/mol"))
    }

    /// The answer to "which one" has to work when it is said.
    @Test func everyNameFindsItsOwnPage() {
        for entry in book.entries {
            let reply = BookTalk(book: book).answer(LookUp(subject: entry.name, wanted: nil))
            #expect(reply.text.hasPrefix("\(entry.name). "), "\(entry.name)")
        }
    }

    @Test func whatItDoesNotHaveIsSaidPlainly() throws {
        let reply = try #require(ask("what's the molecular weight of unobtainium"))
        let hasNumber = reply.text.contains { $0.isNumber }
        #expect(!hasNumber)
        let formula = try #require(ask("what's the formula of cobalt"))
        #expect(formula.text.contains("cobalt"))
    }

    @Test(arguments: ["what's for lunch", "what is wrong with my gel", "what's next", "what is the time", "tell me about your day"])
    func otherQuestionsAreNotForTheBook(words: String) { #expect(ask(words) == nil) }

    @Test(arguments: ["now do that for 50 mL", "what about 50 mL", "and for 50 mL", "same for 50 mils"])
    func followUpsRepeatTheCalculation(words: String) {
        #expect(parser.parse(words).intent == .repeatCalculation(volume: Volume(50, .milliliters)))
    }

    /// Another reagent is another calculation, and must not reuse the last one.
    @Test(arguments: ["what about 50 mL of EDTA", "same for 50 mL of 2 M NaCl"])
    func aFollowUpAboutSomethingElseIsNotARepeat(words: String) {
        if case .repeatCalculation = parser.parse(words).intent { Issue.record("repeated the wrong reagent") }
    }
}
