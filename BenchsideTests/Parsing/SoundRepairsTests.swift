import Lexicon
import Testing

@testable import Benchside

/// Words put back by their sound and their place in the sentence.
struct SoundRepairsTests {
    let parser: IntentParser

    init() throws { parser = IntentParser(lexicon: try LabLexicon.bundled()) }

    @Test(arguments: [("weston", "western"), ("trees", "tris"), ("cliff", "chlor"), ("analysis", "dialysis"), ("corp", "carb")])
    func soundsAlike(heard: String, said: String) {
        let names = ["western", "tris", "chlor", "dialysis", "carb", "kan", "agarose"].map { (name: $0, meaning: $0) }
        #expect(SoundCode.closest(to: heard, among: names, within: 0.45).first == said)
    }

    @Test func nothingCloseIsNothing() {
        #expect(SoundCode.closest(to: "sample", among: [("kan", "kan"), ("agarose", "agarose")], within: 0.45).isEmpty)
        #expect(SoundCode.closest(to: "", among: [("kan", "kan")], within: 0.45).isEmpty)
        #expect(SoundCode("same").distance(to: SoundCode("same")) == 0)
    }

    @Test(arguments: [
        ("how much 100x cliff for 60 mils", "how much 100x chlor for 60 mils"),
        ("how many grams of trice for 1 liter of 2 molar", "how many grams of tris for 1 liter of 2 molar"),
        ("how much gagaroos for a 1.2% gel 40 mils", "how much agarose for a 1.2% gel 40 mils"),
        ("dilute 50 million roller to 2 million roller in 25 mils", "dilute 50 millimolar to 2 millimolar in 25 mils"),
        ("resuspend 25 nano holes of primer at 100 micro mover", "resuspend 25 nanomoles of primer at 100 micromolar"),
    ])
    func thePlaceSaysWhatItWas(heard: String, said: String) throws {
        let first = try #require(parser.soundRepairs(heard, names: []).first)
        #expect("\(parser.parse(first).intent)".lowercased() == "\(parser.parse(said).intent)".lowercased(), "\(first)")
    }

    /// The digits said are the digits kept. Only units and names are put back.
    @Test(arguments: [
        "dilute 50 million roller to 2 million roller in 25 mils", "how much 100x cliff for 60 mils",
        "how many grams of trees for 300 meals of 2 molar", "how much gagaroos for a 1.2% gel 40 mils",
    ])
    func numbersAreNeverChanged(heard: String) {
        func digits(_ text: String) -> [Substring] { text.split { !$0.isNumber && $0 != "." } }
        for repair in parser.soundRepairs(heard, names: []) { #expect(digits(repair) == digits(heard), "\(repair)") }
    }

    /// A million cells is a million cells.
    @Test func millionsOfCellsStay() {
        for repair in parser.soundRepairs("dilute 5 million cells to 1 million cells in 10 mils", names: []) {
            #expect(!repair.contains("5 millimolar"), "\(repair)")
        }
    }

    /// Gels are not all agarose, and no other reagent is guessed for them.
    @Test(arguments: ["how much acrylamide for a 10% gel 10 mils", "how much polyacrylamide for a 12% gel 10 mils"])
    func anotherGelStaysWhatItIs(said: String) {
        #expect(!parser.soundRepairs(said, names: []).contains { $0.contains("agarose") })
    }

    @Test(arguments: [
        "how much kan for 30 mL", "dilute 5 M NaCl to 150 mM in 200 mL", "resuspend 20 nmol of primer at 100 µM",
        "how much agarose for a 1% gel 50 mL", "start a ten minute timer for the gel", "note the pellet was loose",
        "how many grams of NaCl for 1 L of 5 M", "next step", "no",
    ])
    func whatFitsIsLeftAlone(said: String) { #expect(parser.soundRepairs(said, names: ["western"]).isEmpty) }

    @Test func aRunningTimersNameIsFound() throws {
        let heard = "how long is left on the weston"
        let pick = try #require(parser.pick(fromEach: [[heard], [heard]], names: ["western", "gel"], canRepair: true))
        #expect(parser.parse(pick.text).intent == .timeLeft(name: "western") && pick.isContested, "found, and asked about")
        #expect(parser.pick(fromEach: [[heard], [heard]], names: [], canRepair: true)?.text == heard, "nothing to compare with")
    }

    @Test func fifteenAndFiftyAreOfferedOnlyWhenThereIsOne() {
        #expect(parser.otherNumber("start a 15 minute timer") == "start a 50 minute timer")
        #expect(parser.otherNumber("start a 90 minute timer") == "start a 19 minute timer")
        #expect(parser.otherNumber("split 15 mils 1 to 30") == nil)
        #expect(parser.otherNumber("start a 25 minute timer") == nil)
    }
}
