import Foundation
import Testing

@testable import Benchside

@Suite struct ChemicalFormulaTests {
    let book: Reference

    init() throws { book = try BookFixture.book() }

    private func read(_ text: String) throws -> ChemicalFormula { try book.weights.formula(text) }

    /// Each sum was done by hand from the weights on the CIAAW page.
    @Test(arguments: [
        ("NaCl", "58.440"),  // 22.990 + 35.45
        ("CaCl2·2H2O", "147.0080"),  // 40.078 + 70.90 + 2 × (2.0160 + 15.999)
        ("(NH4)2SO4", "132.1340"),  // 28.014 + 8.0640 + 32.06 + 63.996
        ("H2O", "18.0150"), ("K4[Fe(CN)6]", "368.345"), ("CaSO4·0.5H2O", "145.1415"), ("O2", "31.998"),
    ])
    func addsUp(formula: String, sum: String) throws {
        #expect(try book.mass(of: formula).exact == Decimal(string: sum))
    }

    @Test func roundsToWhatTheWeightsSupport() throws {
        #expect(try book.mass(of: "NaCl").molarMass.baseValue == 58.44)
        #expect(try book.mass(of: "CaCl2·2H2O").molarMass.baseValue == 147.01)
        #expect(try book.mass(of: "(NH4)2SO4").molarMass.baseValue == 132.13)
        // Lead varies so much that a second decimal would be made up.
        #expect(try book.mass(of: "PbO").decimals == 1)
    }

    @Test func countsAtoms() throws {
        #expect(try read("Mg3(PO4)2").atoms == ["Mg": 3, "P": 2, "O": 8])
        #expect(try read("CH3(CH2)11OSO3Na").atoms == ["C": 12, "H": 25, "O": 4, "S": 1, "Na": 1])
        #expect(try read("CuSO4·5H2O").atoms == ["Cu": 1, "S": 1, "O": 9, "H": 10])
        // Bigger brackets around small ones.
        #expect(try read("[Co(NH3)6]Cl3").atoms == ["Co": 1, "N": 6, "H": 18, "Cl": 3])
    }

    @Test(arguments: ["CaCl2.2H2O", "CaCl2*2H2O", "CaCl2 • 2H2O", "CaCl₂·2H₂O", " CaCl2∙2H2O "])
    func theDotCanBeWrittenManyWays(text: String) throws {
        #expect(try read(text).plain == "CaCl2·2H2O")
    }

    @Test func capitalsDecide() throws {
        #expect(try read("Co").atoms == ["Co": 1])
        #expect(try read("CO").atoms == ["C": 1, "O": 1])
    }

    @Test(arguments: [
        ("", ChemicalFormula.Problem.empty), ("   ", .empty), ("nacl", .needsCapitals), ("Xy2", .unknownSymbol("Xy")),
        ("NaCl)", .unmatchedBracket), ("(NaCl", .unmatchedBracket), ("(NH4]2", .unmatchedBracket), ("Ca()2", .unmatchedBracket),
        ("2NaCl", .misplacedNumber), ("Na0Cl", .misplacedNumber), ("H02", .misplacedNumber), ("C99999", .misplacedNumber),
        ("CaCl2·2", .misplacedNumber), ("CaCl2·0H2O", .misplacedNumber), ("Na+", .charge), ("SO4^2-", .charge),
        ("Na Cl", .unexpected(" ")), ("CaCl2··2H2O", .unexpected("·")), ("CaCl2·", .unexpected("·")), ("·H2O", .unexpected("·")),
        ("CaCl2·xH2O", .unexpected("x")), ("NaCl?", .unexpected("?")),
    ])
    func refusesTheRest(text: String, problem: ChemicalFormula.Problem) throws {
        #expect(throws: problem) { try read(text) }
    }

    @Test func aLetterFromAnotherAlphabetIsRefused() {
        // The second letter is a Cyrillic "а", which looks the same.
        #expect(throws: ChemicalFormula.Problem.unknownSymbol("Nа")) { try read("Nа") }
    }

    /// A point after an element starts a new part, so nothing can be read as one and a half atoms.
    @Test func aPointAfterACountIsNotADecimal() throws {
        #expect(try read("CuSO4.5H2O").plain == "CuSO4·5H2O")
        #expect(try read("CaSO4.0.5H2O").plain == "CaSO4·0.5H2O")
    }

    @Test func aVeryLongOneIsRefused() {
        #expect(throws: ChemicalFormula.Problem.tooLong) { try read(String(repeating: "C", count: 121)) }
    }

    @Test func noWeightMeansNoSum() {
        #expect(throws: ChemicalFormula.Problem.noStandardWeight("technetium")) { try book.mass(of: "TcO2") }
    }

    @Test func subscriptsAndSpeech() throws {
        let formula = try read("CaCl2·2H2O")
        // The 2 in front of the water is a count of waters, not a subscript.
        #expect(formula.screen == "CaCl₂·2H₂O")
        #expect(formula.spoken(open: "open", close: "close", with: "with") == "C A C L 2, with 2 H 2 O")
        #expect(try read("(NH4)2SO4").screen == "(NH₄)₂SO₄")
        #expect(try read("(NH4)2SO4").spoken(open: "open", close: "close", with: "with") == "open N H 4 close 2 S O 4")
        #expect(try read("CaSO4·0.5H2O").screen == "CaSO₄·0.5H₂O")
        #expect(try read("C12H22O11").screen == "C₁₂H₂₂O₁₁")
    }

    @Test func shortNamesAreNoticed() throws {
        for text in ["PBS", "FBS", "KI", "KOH"] { #expect(try read(text).mayBeShortName, "\(text)") }
        for text in ["NaCl", "H2O", "KNO3", "K"] { #expect(try !read(text).mayBeShortName, "\(text)") }
    }
}
