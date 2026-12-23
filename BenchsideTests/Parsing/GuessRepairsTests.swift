import Lexicon
import Testing
@testable import Benchside

/// What the recognizers wrote for bench talk, and what was said. Every repair ends in a question.
struct GuessRepairsTests {
    let parser: IntentParser

    init() throws { parser = IntentParser(lexicon: try LabLexicon.bundled()) }

    @Test(arguments: [
        ("Master mix for aid reactions.", "master mix for 8 reactions"),
        ("Split 12 mils 123", "split 12 mils 1 to 3"),
        ("How much hundred explore for 60 mils", "how much hundred x chlor for 60 mils"),
        ("How much 100 X clip for 60 mils", "how much 100 x chlor for 60 mils"),
        ("Dilute 100 µg to 10 µg in 50 µL", "dilute 100 µM to 10 µM in 50 µL"),
        ("Raise a 15 nmol of primer at 100 micromela", "resuspend 15 nmol of primer at 100 micromolar"),
        ("Make 250 mils of one XT80 from 50 eggs", "make 250 mils of one x TAE from 50 x"),
        ("Set a 90 second timer for the heat shop", "set a 90 second timer for the heat shock"),
        ("Start a one hour timer for the location", "start a one hour timer for the ligation"),
        ("Remind me in 40 minutes to check the plagues", "remind me in 40 minutes to check the plates"),
        ("No lane three looks smeared", "note lane three looks smeared"),
        ("No tube for leaked in the spin", "note tube 4 leaked in the spin"),
        ("How many grams of trace for 1 L of half mole", "how many grams of tris for 1 L of half molar"),
    ])
    func repairsAreAsked(heard: String, said: String) throws {
        let pick = try #require(parser.pick(fromEach: [[heard], [heard]], canRepair: true))
        #expect(pick.isContested)
        #expect(plain(pick.text) == plain(said), "\(pick.text)")
    }

    /// Ordinary sentences the same patterns must leave alone.
    @Test(arguments: [
        "no", "no, eighty", "not now", "next step", "how much kan for 30 mL", "dilute 5 M NaCl to 150 mM in 200 mL",
        "dilute 10 mg/mL BSA to 100 µg/mL in 5 mL", "resuspend 20 nmol of primer at 100 µM", "split 12 mL 1 to 4",
        "note the pellet was loose", "make 500 mL of 1x TAE from 50x", "start a ten minute timer for the gel",
        "remind me in 20 minutes to check the gel", "how many grams of NaCl for 1 L of 5 M",
        "spin at 12000 g with a 10 cm rotor", "master mix for 8 reactions",
    ])
    func leavesTheRestAlone(said: String) {
        #expect(parser.pick(fromEach: [[said], [said]], canRepair: true) == .init(text: said, isContested: false))
    }

    /// Only a word that sounds like agarose becomes agarose.
    @Test(arguments: ["how much acrylamide for a 10% gel 10 mils", "how much polyacrylamide for a 12% gel 10 mils"])
    func anotherGelIsNotAgarose(said: String) {
        let pick = parser.pick(fromEach: [[said], [said]], canRepair: true)
        #expect(pick?.text.contains("agarose") == false && pick?.rival?.contains("agarose") != true)
    }

    /// While a question waits, "no" has to stay "no".
    @Test func nothingIsRepairedWhileAQuestionWaits() {
        let said = "no the gel ran hot today"
        #expect(parser.pick(fromEach: [[said], [said]], canRepair: false)?.text == said)
    }

    /// Two "tris" spellings mean one reagent, so what counts is what the parser makes of it.
    private func plain(_ text: String) -> String { "\(parser.parse(text).intent)".lowercased() }
}
