import Lexicon
import Testing

@testable import Benchside

/// The language model may reword a request. It may not add, change or drop anything.
@Suite struct RewriteCheckTests {
    let parser: IntentParser

    init() throws { parser = IntentParser(lexicon: try LabLexicon.bundled()) }

    @Test(arguments: [
        ("I need amp in half a liter and my stock is a thousand x", "how much 1000x amp for 500 mL"),
        ("I have ten percent SDS and need fifty mils at one percent", "how do I make 50 mL of 1% SDS from 10%"),
        ("my culture is at 2.5 and I want to start 50 mils at 0.05", "dilute OD 2.5 to 0.05 in 50 mL"),
        ("what's the g force at 13000 with 8.4 centimeters", "what is 13000 rpm in g with an 8.4 cm radius"),
        ("give me a shout in twenty minutes to check the gel", "remind me in 20 minutes to check the gel"),
        ("pour me a 1.5 percent gel, that's sixty mils", "how much agarose for a 1.5% gel, 60 mL"),
        // Said twice, and a "one" that is not a quantity.
        ("fifty mils, yes fifty mils of this one, from 100x amp", "how much 100x amp for 50 mL"),
        ("chlor am fennel call a thousand x in fifty mils", "how much 1000x chloramphenicol for 50 mL"),
    ])
    func acceptsTheSameRequestInOtherWords(said: String, command: String) {
        let result = parser.accept(command, insteadOf: said)
        #expect(result?.intent == parser.parse(command).intent)
        #expect(result?.issues.contains(.reworded) == true)
        #expect(result?.transcript == said)
        // Never high, so it always waits for a yes.
        #expect((result?.confidence ?? .high) < .high)
    }

    @Test(arguments: [
        // A number that was changed, added or left out.
        ("amp for fifty mils from the hundred x", "how much 100x amp for 15 mL"),
        ("I need some amp for fifty mils", "how much 100x amp for 50 mL"),
        ("let me know when ten minutes are up", "stop the digest timer"),
        ("two flasks of fifty mils with 100x amp", "how much 100x amp for 50 mL"),
        // A unit that was changed or made up.
        ("50 microliters of 100x amp stuff", "how much 100x amp for 50 mL"),
        ("kan for ten mils, my stock is fifty", "how much kan for 10 mL, stock concentration is 50 mg/mL"),
        ("spin it at five thousand, ten centimeters", "what rpm is 5000 x g with a radius of 10 cm"),
        ("I spin at five thousand, radius ten centimeters", "what is 5000 rpm in g with a 10 cm radius"),
        // A reagent nobody mentioned.
        ("a hundred x in ten mils please", "how much 100x amp for 10 mL"),
        ("some kan from the hundred x in ten mils", "how much 100x amp for 10 mL"),
        // Things that act on what is already on screen.
        ("that sounds about right to me", "yes"), ("I think we can carry on", "next"),
        ("eighty would be better", "no, make that 80 uL"),
        ("did you see the game", "none"), ("did you see the game", ""),
    ])
    func refusesAnythingThatWasNotSaid(said: String, command: String) {
        #expect(parser.accept(command, insteadOf: said) == nil)
    }

    /// The model may settle "mikes", but the choice is shown.
    @Test func aUnitWithTwoMeaningsIsPointedOut() throws {
        let result = try #require(
            parser.accept("dilute 10 mM to 1 mM in 50 uL", insteadOf: "10 millimolar down to 1 millimolar, fifty mikes"))
        #expect(result.issues.contains { if case .assumedUnit("mikes", _) = $0 { true } else { false } })
    }
}
