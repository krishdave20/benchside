import Lexicon
import Testing

@testable import Benchside

@Suite struct CorrectionTests {
    let parser: IntentParser

    init() throws { parser = IntentParser(lexicon: try LabLexicon.bundled()) }

    private func request(_ phrase: String) throws -> CalculationRequest {
        guard case .calculate(let request) = parser.parse(phrase).intent else {
            throw TestProblem.notACalculation(phrase)
        }
        return request
    }

    @Test func replacesTheOnlyVolume() throws {
        let fixed = try #require(parser.correct(request("how much 100x amp for 10 mL"), with: "eighty microliters"))
        #expect(fixed[.finalVolume] == .volume(Volume(80, .microliters)))
        #expect(fixed[.stockConcentration] == .foldConcentration(FoldConcentration(100, .fold)))
        #expect(fixed.known.count == 3)
    }

    @Test func refusesWhenTheValueFitsTwoNumbers() throws {
        // Stock and target are both molar.
        let dilution = try request("dilute 10 millimolar to 100 micromolar in 200 microliters")
        #expect(parser.correct(dilution, with: "50 micromolar") == nil)
        // Two volumes: 5 µL of stock and 200 µL in total.
        let final = try request("what's the final concentration of 5 uL of 10 mM in 200 uL")
        #expect(parser.correct(final, with: "80 microliters") == nil)
        // Only the stock was said, but the preset target is a second mass concentration.
        let working = try request("how much 50 mg per mL kan for 500 mL")
        #expect(parser.correct(working, with: "100 micrograms per milliliter") == nil)
    }

    @Test func keepsTheTypeOfPercent() throws {
        let glycerol = try #require(parser.correct(request("how much glycerol for 100 mils of 50 percent"), with: "20 percent"))
        #expect(glycerol[.percent] == .percentVolumeVolume(PercentVolumeVolume(20, .percent)))
        let gel = try #require(parser.correct(request("how much agarose for 100 mL at 1.2%"), with: "two percent"))
        #expect(gel[.percent] == .percentWeightVolume(PercentWeightVolume(2, .percent)))
    }

    @Test(arguments: ["eighty", "eighty grams", "purple", ""])
    func refusesValuesThatDoNotFit(text: String) throws {
        #expect(try parser.correct(request("how much 100x amp for 10 mL"), with: text) == nil)
    }

    @Test func repeatsForANewVolume() throws {
        let again = try #require(
            parser.repeating(request("how much 100x amp for 10 mL"), for: Volume(20, .milliliters)))
        #expect(again[.finalVolume] == .volume(Volume(20, .milliliters)))
        #expect(try parser.repeating(request("what is 13000 rpm in g with an 8.4 cm radius"), for: Volume(1, .liters)) == nil)
    }

    @Test func anAnswerSettlesOnlyItsOwnQuestion() {
        let fifty = Volume(50, .microliters)
        let ambiguous = ParseIssue.ambiguousUnit(
            spoken: "mikes", candidates: [.volume(fifty), .mass(Mass(50, .micrograms))])
        let issues = [ambiguous, .missingUnit(50), .unusedNumber("12")]
        #expect(issues.settled(by: .volume(fifty)) == [.unusedNumber("12")])
        #expect(issues.settled(by: .volume(Volume(60, .microliters))) == issues)
    }
}

enum TestProblem: Error { case notACalculation(String) }
