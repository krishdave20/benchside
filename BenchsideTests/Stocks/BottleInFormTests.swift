import Foundation
import Lexicon
import Testing

@testable import Benchside

struct BottleInFormTests {
    private let us = Locale(identifier: "en_US")
    private let lexicon: LabLexicon
    private let kan: Stock
    private let dye: Stock

    init() throws {
        lexicon = try LabLexicon.bundled()
        kan = Stock(name: "Kan", concentration: try LabelConcentration(50, .milligramsPerMilliliter), note: "door")
        dye = Stock(name: "Loading dye", concentration: try LabelConcentration(6, .fold))
    }

    private func unit(_ symbol: String, _ field: Field, in form: CalculatorForm) throws -> (UnitChoice, FormLine) {
        let line = try #require(form.lines.first { $0.field == field })
        return (try #require(line.units.first { $0.symbol == symbol }), line)
    }

    private func antibiotic() -> CalculatorForm {
        var form = CalculatorForm(.antibiotic)
        form.pick("kanamycin")
        form.setText("250", for: .finalVolume)
        return form
    }

    /// 50 µg/mL × 250 mL = 12.5 mg, and 12.5 mg / 50 mg/mL = 250 µL, the same as when typed.
    @Test func theBottleFillsInAndIsNamedInTheRecord() throws {
        var form = antibiotic()
        #expect(form.outcome(lexicon: lexicon, locale: us) == .incomplete)
        let isUsed = form.use(kan, locale: us)
        #expect(isUsed)
        guard case .done(let record) = form.outcome(lexicon: lexicon, locale: us) else { Issue.record("no answer"); return }
        let volume = try #require(record.results.first?.value.quantity as? Volume)
        #expect(close(volume, Volume(250, .microliters)))
        let source = try #require(record.inputs.first { $0.field == .stockConcentration }?.source)
        #expect(source.contains("Kan") && source.contains("door"))
        #expect(record.inputs.first { $0.field == .finalVolume }?.source == nil)
    }

    @Test func theSessionKeepsWhichBottleItWas() throws {
        var form = antibiotic()
        form.use(kan, locale: us)
        guard case .done(let record) = form.outcome(lexicon: lexicon, locale: us) else { Issue.record("no answer"); return }
        let logged = form.logged(record)
        #expect(logged.record == record && logged.reagent == "kanamycin")
        #expect(logged.bottle == .init(id: kan.id, name: "Kan"))
        // Typing over the number lets go of the bottle, so the session must not name it.
        form.setText("49", for: .stockConcentration)
        #expect(form.logged(record).bottle == nil)
    }

    @Test(arguments: [Calculator.dilution, .serialDilution]) func dilutionsTakeAnyBottle(calculator: Calculator) throws {
        for unit in LabelConcentration.Unit.allCases {
            var form = CalculatorForm(calculator)
            let bottle = Stock(name: "x", concentration: try LabelConcentration(2.5, unit))
            let isUsed = form.use(bottle, locale: us)
            #expect(isUsed)
            #expect(form.bottle == bottle)
            let line = try #require(form.lines.first)
            #expect(form.text(line.field) == "2.5")
            #expect(form.unit(line)?.symbol == unit.rawValue)
        }
    }

    @Test func aBottleWithTheWrongKindOfUnitIsNotUsed() {
        var form = antibiotic()
        #expect(!form.canUse(dye))
        let isUsed = form.use(dye, locale: us)
        #expect(!isUsed)
        #expect(form.bottle == nil)
        #expect(form.text(.stockConcentration) == "")
        var gel = CalculatorForm(.gel)
        let isUsedInGel = gel.use(kan, locale: us)
        #expect(!isUsedInGel)
    }

    // MARK: Letting go

    @Test func typingOverTheNumberLetsGoOfTheBottle() {
        var form = antibiotic()
        form.use(kan, locale: us)
        form.setText("50", for: .stockConcentration)
        #expect(form.bottle == kan)
        form.setText("60", for: .stockConcentration)
        #expect(form.bottle == nil)
        #expect(form.text(.stockConcentration) == "60")
    }

    @Test func changingTheUnitLetsGoOfTheBottle() throws {
        var form = antibiotic()
        form.use(kan, locale: us)
        let (micro, line) = try unit("µg/mL", .stockConcentration, in: form)
        form.setUnit(micro, for: line)
        #expect(form.bottle == nil)
    }

    /// The danger is kanamycin's 50 mg/mL standing under ampicillin.
    @Test func anotherAntibioticPutsTheBottleBack() {
        var form = antibiotic()
        form.use(kan, locale: us)
        form.pick("kanamycin")
        #expect(form.bottle == kan)
        form.pick("ampicillin")
        #expect(form.bottle == nil)
        #expect(form.text(.stockConcentration) == "")
    }

    @Test func anotherKindOfTargetPutsTheBottleBack() throws {
        var form = CalculatorForm(.dilution)
        form.use(kan, locale: us)
        let (molar, line) = try unit("mM", .targetConcentration, in: form)
        form.setUnit(molar, for: line)
        #expect(form.bottle == nil)
        #expect(form.text(.stockConcentration) == "")
    }

    @Test func puttingItBackOrClearingTakesTheNumberToo() {
        var form = antibiotic()
        form.use(kan, locale: us)
        form.putBottleBack()
        #expect(form.text(.stockConcentration) == "")
        form.use(kan, locale: us)
        form.clear()
        #expect(form.bottle == nil && form.isEmpty)
    }

    // MARK: Last time

    @Test func lastTimesBottleComesBackOnlyIfItIsUnchanged() throws {
        var form = antibiotic()
        form.use(kan, locale: us)
        let last = try JSONDecoder().decode(
            CalculatorForm.Entries.self, from: JSONEncoder().encode(form.entries))

        var next = CalculatorForm(.antibiotic, remembering: last)
        #expect(next.bottle == nil)
        var moved = kan
        moved.note = "freezer"
        next.refill(from: last, bottles: [moved])
        #expect(next.bottle == moved)
        #expect(next.text(.stockConcentration) == "50")

        var remade = kan
        remade.concentration = try LabelConcentration(100, .milligramsPerMilliliter)
        for bottles in [[remade], []] {
            next.refill(from: last, bottles: bottles)
            #expect(next.bottle == nil)
            #expect(next.text(.stockConcentration) == "")
            #expect(next.text(.finalVolume) == "250")
        }
    }

    @Test func entriesSavedBeforeThereWereBottlesStillLoad() throws {
        let old = Data(#"{"text":{"percent":"2"},"units":{}}"#.utf8)
        #expect(try JSONDecoder().decode(CalculatorForm.Entries.self, from: old).text["percent"] == "2")
    }

    @Test func aNumberSurvivesTheTripThroughAnyKeyboard() {
        for name in ["en_US", "de_DE", "fr_FR", "ar_EG"] {
            let locale = Locale(identifier: name)
            for number in [0.00001, 0.1, 2.5, 50, 5000, 1_234_567] {
                #expect(NumberEntry.read(NumberEntry.text(number, locale: locale), locale: locale) == number, "\(name) \(number)")
            }
        }
    }
}
