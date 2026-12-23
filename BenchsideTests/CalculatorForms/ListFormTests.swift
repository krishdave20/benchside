import Foundation
import Lexicon
import Testing

@testable import Benchside

/// The forms with a list, and the one for a sequence.
struct ListFormTests {
    private let us = Locale(identifier: "en_US")
    private let lexicon: LabLexicon

    init() throws { lexicon = try LabLexicon.bundled() }

    private func outcome(_ form: CalculatorForm) -> CalculatorForm.Outcome { form.outcome(lexicon: lexicon, locale: us) }

    private func record(_ form: CalculatorForm) throws -> CalculationRecord {
        guard case .done(let record) = outcome(form) else {
            Issue.record("\(outcome(form))")
            throw CancellationError()
        }
        return record
    }

    /// 1 µg at 250 ng/µL, 10X buffer, 50 µL.
    private var digest: CalculatorForm {
        var form = CalculatorForm(.digest)
        for (field, text) in [(Field.dnaMass, "1"), (.dnaConcentration, "250"), (.bufferConcentration, "10"), (.totalVolume, "50")] {
            form.setText(text, for: field)
        }
        return form
    }

    private func fill(_ form: inout CalculatorForm, row: Int, _ name: String, _ numbers: [(Field, String)], unit: String? = nil) throws {
        form.rename(row: row, to: name)
        for (field, text) in numbers {
            let line = try #require(form.calculator.rowLines.first { $0.field == field })
            if let unit { form.setUnit(try #require(line.units.first { $0.symbol == unit }), for: line, row: row) }
            form.setText(text, for: field, row: row)
        }
    }

    @Test func aDoubleDigestAddsUp() throws {
        var form = digest
        #expect(outcome(form) == .incomplete)
        try fill(&form, row: 0, "EcoRI", [(.enzymeActivity, "10"), (.stockConcentration, "20")])
        form.addRow()
        try fill(&form, row: 1, "", [(.enzymeActivity, "20"), (.stockConcentration, "10")])
        let results = try record(form).results
        func volume(_ field: Field, _ name: String? = nil) throws -> Double {
            let item = try #require(results.first { $0.field == field && (name == nil || $0.name == name) })
            return try #require(item.value.quantity as? Volume).value(in: .microliters)
        }
        // 4 µL of DNA, 5 of buffer, 0.5 and 2 of enzyme, and water to 50.
        #expect(close(try volume(.dnaVolume), 4))
        #expect(close(try volume(.bufferVolume), 5))
        #expect(close(try volume(.enzymeVolume, "EcoRI"), 0.5))
        #expect(close(try volume(.enzymeVolume, "2"), 2))
        #expect(close(try volume(.waterVolume), 38.5))
    }

    @Test func aHalfFilledRowHoldsTheAnswerBack() throws {
        var form = digest
        try fill(&form, row: 0, "EcoRI", [(.enzymeActivity, "10"), (.stockConcentration, "20")])
        // A blank row is not in the way, and one with only a name is.
        form.addRow()
        #expect(try record(form).results.filter { $0.field == .enzymeVolume }.count == 1)
        form.rename(row: 1, to: "BamHI")
        #expect(outcome(form) == .incomplete)
        form.setText("1,5", for: .enzymeActivity, row: 1)
        #expect(outcome(form) == .unreadable(.enzymeActivity))
        form.removeRow(1)
        #expect(try record(form).results.contains { $0.field == .waterVolume })
        // 4 µL of DNA, 0.4 of buffer and 0.5 of enzyme are more than 4 µL.
        form.setText("4", for: .totalVolume)
        #expect(outcome(form) == .refused(.partExceedsWhole(part: .components, whole: .totalVolume)))
    }

    /// 500 mL to 2 L is four times everything.
    @Test func aRecipeScalesMassesAndVolumes() throws {
        var form = CalculatorForm(.recipe)
        form.setText("500", for: .recipeVolume)
        form.setText("2000", for: .finalVolume)
        try fill(&form, row: 0, "Salt", [(.amount, "4")], unit: "g")
        form.addRow()
        #expect(form.unit(form.calculator.rowLines[0], row: 1)?.symbol == "g")
        try fill(&form, row: 1, "Buffer", [(.amount, "25")], unit: "mL")
        let results = try record(form).results
        #expect(results.map(\.name) == ["Salt", "Buffer"])
        #expect(close(try #require(results[0].value.quantity as? Mass), Mass(16, .grams)))
        #expect(close(try #require(results[1].value.quantity as? Volume), Volume(100, .milliliters)))
    }

    @Test func theLastRecipeComesBackWhole() throws {
        let defaults = try #require(UserDefaults(suiteName: "ListFormTests"))
        defer { defaults.removePersistentDomain(forName: "ListFormTests") }
        var form = CalculatorForm(.recipe)
        try fill(&form, row: 0, "Salt", [(.amount, "4")])
        form.save(to: defaults)
        let last = try #require(CalculatorForm.last(.recipe, in: defaults))
        var next = CalculatorForm(.recipe, remembering: last)
        #expect(next.isEmpty)
        next.refill(from: last, bottles: [])
        #expect(next == form)
        next.clear()
        #expect(next.isEmpty && next.rows.count == 1)
    }

    /// Saved before there were lists.
    @Test func olderFormsStillOpen() throws {
        let old = Data(#"{"text":{"volume":"60"},"units":{"volume":"mL"}}"#.utf8)
        let entries = try JSONDecoder().decode(CalculatorForm.Entries.self, from: old)
        #expect(entries.text == ["volume": "60"] && entries.rows == nil)
    }

    // MARK: Primers

    @Test func aSequenceAloneGivesAllButTheMeltingTemperature() throws {
        var form = CalculatorForm(.primerTools)
        form.setText("aatg ccgt", for: .sequence)
        let results = try record(form).results
        #expect(results.map(\.field) == [.gcContent, .sequenceLength, .reverseComplement])
        #expect(results[0].value == .percent(50))
        #expect(results[2].value == .text("ACGGCATT"))
        #expect(QuantityText().spoken(results[2].value, field: .reverseComplement) == "A C G G C A T T")
    }

    @Test func bothConcentrationsAddTheMeltingTemperature() throws {
        var form = CalculatorForm(.primerTools)
        form.setText("CGTTGA", for: .sequence)
        form.setText("400", for: .strandConcentration)
        #expect(try record(form).results.count == 3)
        form.setText("1000", for: .sodium)
        let result = try record(form)
        let sequence = try DNASequence("CGTTGA")
        let expected = try PrimerMelting.temperature(
            of: sequence, totalStrands: MolarConcentration(400, .micromolar), sodium: MolarConcentration(1, .molar))
        #expect(result.results.first == expected.record.results.first)
        #expect(result.results.first?.isEstimate == true)
        #expect(result.warnings == expected.record.warnings)
    }

    @Test func aTypoInASequenceIsNamed() {
        var form = CalculatorForm(.primerTools)
        form.setText("ACGU", for: .sequence)
        #expect(outcome(form) == .refused(.invalidBase("U", position: 4)))
    }

    // MARK: Words

    @Test func everyListHasItsWords() {
        for calculator in Calculator.allCases where !calculator.rowLines.isEmpty {
            #expect(Copy.lookup("calc.row.add.\(calculator.rawValue)") != nil)
            #expect(Copy.lookup("calc.row.name.\(calculator.rawValue)") != nil)
        }
        for group in Calculator.Group.allCases {
            #expect(Copy.lookup("calc.group.\(group.rawValue)") != nil && Copy.lookup("calc.group.line.\(group.rawValue)") != nil)
        }
    }
}
