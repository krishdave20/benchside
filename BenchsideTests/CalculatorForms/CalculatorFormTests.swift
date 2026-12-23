import Foundation
import Lexicon
import Testing
import UIKit

@testable import Benchside

struct CalculatorFormTests {
    private let us = Locale(identifier: "en_US")
    private let lexicon: LabLexicon

    init() throws { lexicon = try LabLexicon.bundled() }

    /// Fills in a form the way a person would. A unit is only set if it is given.
    private func fill(
        _ calculator: Calculator, _ entries: [(Field, String, String?)], choice: String? = nil
    ) throws -> CalculatorForm {
        var form = CalculatorForm(calculator)
        if let choice { form.pick(choice) }
        for (field, text, unit) in entries {
            let line = try #require(form.lines.first { $0.field == field }, "\(calculator) has no \(field)")
            if let unit { form.setUnit(try #require(line.units.first { $0.symbol == unit }), for: line) }
            form.setText(text, for: field)
        }
        return form
    }

    private func record(_ form: CalculatorForm) throws -> CalculationRecord {
        guard case .done(let record) = form.outcome(lexicon: lexicon, locale: us) else {
            Issue.record("\(form.calculator): \(form.outcome(lexicon: lexicon, locale: us))")
            throw CancellationError()
        }
        return record
    }

    struct Example: Sendable {
        let calculator: Calculator
        var choice: String?
        let entries: [(Field, String, String?)]
        let result: Field
        let expected: RecordedValue
    }

    /// Worked by hand, one for each calculator.
    static let examples: [Example] = [
        // 1 × 10 mL / 100 = 0.1 mL
        Example(
            calculator: .dilution, entries: [(.stockConcentration, "100", "X"), (.targetConcentration, "1", nil), (.finalVolume, "10", "mL")],
            result: .stockVolume, expected: Volume(100, .microliters).recorded),
        // 50 µg/mL × 250 mL = 12.5 mg, and 12.5 mg / 50 mg/mL = 0.25 mL
        Example(
            calculator: .antibiotic, choice: "kanamycin",
            entries: [(.stockConcentration, "50", "mg/mL"), (.finalVolume, "250", "mL")],
            result: .stockVolume, expected: Volume(250, .microliters).recorded),
        // 1 M × 0.5 L × 58.44 g/mol
        Example(
            calculator: .molarity, choice: "sodium chloride", entries: [(.concentration, "1", "M"), (.volume, "500", "mL")],
            result: .mass, expected: Mass(29.22, .grams).recorded),
        // 10 g per 100 mL, for 50 mL
        Example(
            calculator: .percentWeight, entries: [(.percent, "10", nil), (.volume, "50", "mL")],
            result: .mass, expected: Mass(5, .grams).recorded),
        Example(
            calculator: .percentVolume, entries: [(.percent, "70", nil), (.volume, "500", "mL")],
            result: .liquidVolume, expected: Volume(350, .milliliters).recorded),
        Example(
            calculator: .gel, entries: [(.percent, "1", nil), (.volume, "60", "mL")],
            result: .mass, expected: Mass(0.6, .grams).recorded),
        // 50 ng × (1000 / 5000) × 3
        Example(
            calculator: .ligation,
            entries: [(.vectorMass, "50", "ng"), (.vectorLength, "5", "kb"), (.insertLength, "1000", "bp"), (.molarRatio, "3", nil)],
            result: .insertMass, expected: Mass(30, .nanograms).recorded),
        // 25 nmol / 100 µM = 0.25 mL
        Example(
            calculator: .primer, entries: [(.amount, "25", "nmol"), (.targetConcentration, "100", "µM")],
            result: .volume, expected: Volume(250, .microliters).recorded),
        // 0.5 × 50 µg/mL × 10
        Example(
            calculator: .dnaConcentration, entries: [(.a260, "0.5", nil), (.dilutionFactor, "10", nil)],
            result: .concentration, expected: MassConcentration(250, .microgramsPerMilliliter).recorded),
        // 0.75 × 10 / 1.5 per (mg/mL · cm)
        Example(
            calculator: .protein, entries: [(.a280, "0.75", nil), (.extinctionCoefficient, "1.5", nil), (.dilutionFactor, "10", nil)],
            result: .concentration, expected: MassConcentration(5, .milligramsPerMilliliter).recorded),
        // 1000 bp weighs 607,557.9 g/mol. 607.5579 ng is 1 pmol.
        Example(
            calculator: .dnaAmount, entries: [(.dnaMass, "607.5579", "ng"), (.sequenceLength, "1", "kb")],
            result: .amount, expected: Amount(1, .picomoles).recorded),
        // 100 colonies from 1 ng, with a tenth of the tube plated: 1000 per ng
        Example(
            calculator: .transformation,
            entries: [(.colonies, "100", nil), (.dnaMass, "1", "ng"), (.outgrowthVolume, "1", "mL"), (.volumePlated, "100", "µL")],
            result: .transformationEfficiency, expected: ColoniesPerMass(1e6, .perMicrogram).recorded),
        // OD 2 to OD 0.1 in 50 mL
        Example(
            calculator: .targetOpticalDensity,
            entries: [(.opticalDensity, "2", nil), (.targetOpticalDensity, "0.1", nil), (.finalVolume, "50", "mL")],
            result: .stockVolume, expected: Volume(2.5, .milliliters).recorded),
        // Two doublings in an hour
        Example(
            calculator: .growth, entries: [(.firstReading, "0.1", nil), (.secondReading, "0.4", nil), (.elapsedTime, "60", "min")],
            result: .doublingTime, expected: TimeSpan(30, .minutes).recorded),
        // 150 × 100,000 / 0.1 mL
        Example(
            calculator: .colonies, entries: [(.colonies, "150", nil), (.dilutionFactor, "100000", nil), (.volumePlated, "100", "µL")],
            result: .colonyDensity, expected: ColonyDensity(1.5e8, .perMilliliter).recorded),
        // 200 cells in 4 squares of 0.1 µL, diluted twofold
        Example(
            calculator: .cellCount,
            entries: [(.liveCells, "200", nil), (.deadCells, "0", nil), (.squaresCounted, "4", nil), (.dilutionFactor, "2", nil)],
            result: .liveCells, expected: CellDensity(1e6, .perMilliliter).recorded),
        Example(
            calculator: .split, entries: [(.suspensionVolume, "8", "mL"), (.splitRatio, "4", nil), (.finalVolume, "15", "mL")],
            result: .suspensionVolume, expected: Volume(2, .milliliters).recorded),
        // 10,000 × 10 cm² = 100,000 cells, at a million per mL
        Example(
            calculator: .seeding,
            entries: [
                (.seedingDensity, "10000", nil), (.growthArea, "10", nil), (.cellDensity, "1000000", nil), (.wellCount, "6", nil),
                (.finalVolume, "2", "mL"),
            ],
            result: .suspensionVolume, expected: Volume(100, .microliters).recorded),
        // 1.118e-5 × 10 cm × 10,000²
        Example(
            calculator: .force, entries: [(.speed, "10000", nil), (.rotorRadius, "10", "cm")],
            result: .force, expected: CentrifugalForce(11_180, .timesGravity).recorded),
        Example(
            calculator: .speed, entries: [(.force, "11180", nil), (.rotorRadius, "100", "mm")],
            result: .speed, expected: RotationalSpeed(10_000, .rpm).recorded),
    ]

    @Test(arguments: examples) func answersMatchTheHandWorkedOnes(example: Example) throws {
        let record = try record(fill(example.calculator, example.entries, choice: example.choice))
        let result = try #require(record.results.first { $0.field == example.result }?.value.quantity)
        let expected = try #require(example.expected.quantity)
        #expect(type(of: result) == type(of: expected))
        #expect(close(result.baseValue, expected.baseValue, relative: 1e-3), "\(result) \(expected)")
    }

    @Test func serialDilutionAndCellsFromODWork() throws {
        let series = try record(fill(
            .serialDilution,
            [(.startConcentration, "1", "mM"), (.dilutionFactor, "2", nil), (.wellCount, "8", nil), (.volumePerWell, "100", "µL")]))
        #expect(series.results.filter { $0.field == .concentration }.count == 8)
        let cells = try record(fill(.opticalDensity, [(.opticalDensity, "0.5", nil)]))
        #expect(cells.results.first?.isEstimate == true)
    }

    // MARK: Filling in

    @Test(arguments: Calculator.allCases) func anEmptyFormIsNotAnError(calculator: Calculator) {
        #expect(CalculatorForm(calculator).outcome(lexicon: lexicon, locale: us) == .incomplete)
    }

    @Test func aDoubtfulNumberStopsTheAnswer() throws {
        let form = try fill(.gel, [(.percent, "1,5", nil), (.volume, "60", "mL")])
        #expect(form.outcome(lexicon: lexicon, locale: us) == .unreadable(.percent))
    }

    @Test func impossibleNumbersAreRefused() throws {
        let form = try fill(
            .dilution, [(.stockConcentration, "1", "X"), (.targetConcentration, "10", nil), (.finalVolume, "10", "mL")])
        #expect(form.outcome(lexicon: lexicon, locale: us) == .refused(.targetExceedsStock))
    }

    @Test func changingTheKindOfUnitChangesBothAndDropsTheOldNumber() throws {
        var form = try fill(.dilution, [(.stockConcentration, "100", "X"), (.targetConcentration, "1", nil)])
        let stock = form.lines[0]
        form.setUnit(try #require(stock.units.first { $0.symbol == "mM" }), for: stock)
        #expect(form.unit(form.lines[1])?.symbol == "mM")
        #expect(form.text(.targetConcentration) == "")
        // From mM to M is the same kind, so the target stays.
        form.setText("5", for: .targetConcentration)
        form.setUnit(try #require(stock.units.first { $0.symbol == "M" }), for: stock)
        #expect(form.unit(form.lines[1])?.symbol == "mM")
        #expect(form.text(.targetConcentration) == "5")
    }

    @Test func theUsualConcentrationIsShownWithItsSource() throws {
        let record = try record(fill(
            .antibiotic, [(.stockConcentration, "100", "mg/mL"), (.finalVolume, "10", "mL")], choice: "ampicillin"))
        #expect(record.inputs.first { $0.field == .targetConcentration }?.source != nil)
    }

    @Test func anUnlistedReagentNeedsItsMolarMass() throws {
        var form = try fill(.molarity, [(.concentration, "1", "M"), (.volume, "1", "L")], choice: Calculator.otherReagent)
        #expect(form.outcome(lexicon: lexicon, locale: us) == .incomplete)
        form.setText("100", for: .molarMass)
        let mass = try #require(record(form).results.first?.value.quantity as? Mass)
        #expect(close(mass, Mass(100, .grams)))
    }

    /// A menu that offered a bottle the calculator could not weigh would be a dead end.
    @Test func everyReagentOnTheMenuWorks() throws {
        for name in Calculator.options(.reagent, in: lexicon) where name != Calculator.otherReagent {
            _ = try record(fill(.molarity, [(.concentration, "1", "M"), (.volume, "1", "L")], choice: name))
        }
        for name in Calculator.options(.antibiotic, in: lexicon) {
            _ = try record(fill(.antibiotic, [(.stockConcentration, "500", "mg/mL"), (.finalVolume, "1", "L")], choice: name))
        }
    }

    // MARK: Last time

    @Test func onlyUnitsComeBackByThemselves() throws {
        let defaults = try #require(UserDefaults(suiteName: "CalculatorFormTests"))
        defer { defaults.removePersistentDomain(forName: "CalculatorFormTests") }
        let first = try fill(.gel, [(.percent, "2", nil), (.volume, "0.1", "L")])
        first.save(to: defaults)
        let last = try #require(CalculatorForm.last(.gel, in: defaults))
        var next = CalculatorForm(.gel, remembering: last)
        #expect(next.isEmpty)
        #expect(next.unit(next.lines[1])?.symbol == "L")
        next.refill(from: last, bottles: [])
        #expect(next == first)
    }

    // MARK: Names and pictures

    @Test(arguments: Calculator.allCases) func everyCalculatorHasANameAndASymbol(calculator: Calculator) {
        #expect(Copy.lookup("calc.name.\(calculator.rawValue)") != nil)
        #expect(UIImage(systemName: calculator.symbol) != nil, "\(calculator.symbol)")
        for line in calculator.lines(picked: nil) { if let label = line.label { #expect(Copy.lookup(label) != nil) } }
    }

    @Test func everyCalculatorIsInOneGroup() {
        #expect(Calculator.Group.allCases.flatMap(\.members).count == Calculator.allCases.count)
    }
}
