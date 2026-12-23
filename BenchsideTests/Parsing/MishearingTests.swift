import Lexicon
import Testing

@testable import Benchside

/// What Apple's recognizer wrote for lab words in our recordings, and what was said.
@Suite struct MishearingTests {
    let parser: IntentParser

    init() throws { parser = IntentParser(lexicon: try LabLexicon.bundled()) }

    @Test(arguments: [
        ("how much hundred exam for 10 mils", "how much 100x amp for 10 mL"),
        ("how much hundred xm for 10 mils", "how much 100x amp for 10 mL"),
        ("how much hundred x car for 30 mils", "how much 100x carb for 30 mL"),
        ("how much gone for 250 mils of LB", "how much kan for 250 mL"),
        ("how much can for 250 mils of LB", "how much kan for 250 mL"),
        ("how many grams of trees for 500 mils of one molar", "how many grams of tris for 500 mL of 1 M"),
        ("how many grams of tries for 500 mils of one mower", "how many grams of tris for 500 mL of 1 M"),
        ("dilute 10 millimolar to 100 micro miller in 200 microliters", "dilute 10 mM to 100 uM in 200 uL"),
    ])
    func readsWhatWasMeantAndAsks(heard: String, said: String) {
        let result = parser.parse(heard)
        #expect(result.intent == parser.parse(said).intent)
        // A guess at a word is never run without a yes.
        #expect(result.confidence < .high)
    }

    @Test func splitsANameFromItsX() {
        #expect(parser.parse("dilute 50x TAE to 1 XTAE in 500 mL").intent == parser.parse("dilute 50x TAE to 1x TAE in 500 mL").intent)
    }

    /// Written oddly, but it can only mean one thing, so it needs no question.
    @Test(arguments: [
        ("what RPM is 5000 XG with a 10 centimeter radius", "what rpm is 5000 x g with a 10 cm radius"),
        ("how many grams of tris for 5 00 mils of 1 molar", "how many grams of tris for 500 mL of 1 M"),
        ("what do I add for 1 000 x kan in 4 00 mils", "what do I add for 1000x kan in 400 mL"),
        ("dilute OD 3 to 0 .125 in 25 mils", "dilute OD 3 to 0.125 in 25 mL"),
    ])
    func joinsWhatWasWrittenInPieces(heard: String, said: String) {
        let result = parser.parse(heard)
        #expect(result.intent == parser.parse(said).intent)
        #expect(result.confidence == parser.parse(said).confidence)
    }

    /// "2 .5 mL tubes" is two numbers, so this is only a guess.
    @Test func asksAboutADecimalWrittenApart() {
        let result = parser.parse("dilute 10 millimolar to 1 .5 millimolar in 200 microliters")
        #expect(result.intent == parser.parse("dilute 10 mM to 1.5 mM in 200 uL").intent)
        #expect(result.confidence < .high)
    }

    /// "For a one point five" was once written as "401.5". No gel is that strong.
    @Test func anImpossibleGelIsNeverWorkedOut() {
        var conversation = Conversation(parser: parser)
        _ = conversation.hear("How much agarose 401.5% gel 60 mils")
        switch conversation.phase {
        case .proposed, .answered: Issue.record("worked out a 401.5% gel")
        default: break
        }
    }

    @Test func whatDoIAddIsACalculation() {
        let result = parser.parse("what do I add for 1000x kan in 400 mL")
        #expect(result.intent == parser.parse("how much 1000x kan for 400 mL").intent)
        #expect(result.confidence == .high)
    }

    @Test func separateNumbersStaySeparate() {
        #expect(parser.withDigits("5 10 minute steps") == "5 10 minute steps")
        #expect(parser.withDigits("tube 1 500") == "tube 1 500")
    }

    @Test(arguments: ["note the exam is on Monday", "can you hear me", "the trees look nice today", "how much water for the car"])
    func leavesOrdinaryWordsAlone(said: String) {
        if case .calculate = parser.parse(said).intent { Issue.record("read as a calculation") }
    }

    @Test func asksForTheRestWhenOnlyTheDrugIsNamed() {
        guard case .calculate(let request) = parser.parse("how much amp").intent else {
            Issue.record("not a calculation")
            return
        }
        #expect(request.reagent?.canonical == "ampicillin")
        #expect(request.inputs == nil)
        #expect(!request.missing.isEmpty)
    }

    @Test func writesNumbersAsDigits() {
        #expect(parser.withDigits("half a liter from ten millimolar") == "0.5 liter from 10 millimolar")
        #expect(parser.withDigits("this one please") == "this one please")
    }
}
