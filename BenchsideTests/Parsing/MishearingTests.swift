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
