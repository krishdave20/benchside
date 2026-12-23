import Foundation
import Lexicon
import Testing

@testable import Benchside

@Suite struct HabitTests {
    private let big = Habits.Value(number: 500, unit: "mL")
    private let small = Habits.Value(number: 250, unit: "mL")

    private func habits(_ values: Habits.Value...) -> Habits {
        values.reduce(into: Habits()) { $0.add($1, for: "a") }
    }

    @Test func itTakesThreeTimes() {
        #expect(habits(small, small).suggestion(for: "a") == nil)
        #expect(habits(small, small, small).suggestion(for: "a") == .init(value: small, times: 3))
        #expect(habits(small, small, small).suggestion(for: "b") == nil)
    }

    @Test func itHasToBeAtLeastHalfOfThem() {
        let others = (1...4).map { Habits.Value(number: Double($0), unit: "mL") }
        var mixed = habits(small, small, small)
        others.prefix(3).forEach { mixed.add($0, for: "a") }
        #expect(mixed.suggestion(for: "a")?.times == 3)
        mixed.add(others[3], for: "a")
        #expect(mixed.suggestion(for: "a") == nil)
    }

    @Test func aTieGoesToTheLatest() {
        #expect(habits(big, small, big, small, big, small).suggestion(for: "a")?.value == small)
        #expect(habits(small, big, small, big, small, big).suggestion(for: "a")?.value == big)
    }

    @Test func aNewHabitReplacesTheOldOne() {
        var changed = Habits()
        for _ in 0..<50 { changed.add(small, for: "a") }
        for _ in 0..<6 { changed.add(big, for: "a") }
        #expect(changed.suggestion(for: "a")?.value == big)
        #expect(changed.values["a"]?.count == Habits.kept)
    }

    @Test func aNumberThatCannotBeSavedIsLeftOut() {
        #expect(habits(.init(number: .infinity, unit: "mL")).isEmpty)
    }
}

@Suite struct HabitFormTests {
    private let lexicon: LabLexicon
    private let defaults: UserDefaults
    private let us = Locale(identifier: "en_US")

    init() throws {
        lexicon = try LabLexicon.bundled()
        defaults = try #require(UserDefaults(suiteName: "habits.\(UUID())"))
    }

    private func dilution(final: String = "250") throws -> CalculatorForm {
        var form = CalculatorForm(.dilution)
        for line in form.lines {
            let isVolume = line.field == .finalVolume
            form.setUnit(try #require(line.units.first { $0.symbol == (isVolume ? "mL" : "mM") }), for: line)
            form.setText(isVolume ? final : line.field == .stockConcentration ? "100" : "5", for: line.field)
        }
        return form
    }

    private func learn(_ form: CalculatorForm, times: Int = 3) {
        for _ in 0..<times { form.learn(from: form.outcome(lexicon: lexicon, locale: us), in: defaults, locale: us) }
    }

    private func line(_ field: Field, of form: CalculatorForm) throws -> FormLine { try #require(form.lines.first { $0.field == field }) }

    @Test func aUsualValueIsOfferedAndNeverFilledIn() throws {
        learn(try dilution())
        var form = CalculatorForm(.dilution)
        let volume = try line(.finalVolume, of: form)
        let found = try #require(form.suggestion(for: volume, from: .saved(in: defaults)))
        #expect(found == .init(value: .init(number: 250, unit: "mL"), times: 3))
        #expect(form.isEmpty)

        form.use(found.value, for: volume, locale: us)
        #expect(form.text(.finalVolume) == "250")
        #expect(form.unit(volume)?.symbol == "mL")
        #expect(form.suggestion(for: volume, from: .saved(in: defaults)) == nil)
    }

    /// An old stock or reading in the field could pass for the real one.
    @Test func measurementsAndStocksAreNotCounted() throws {
        learn(try dilution())
        let form = CalculatorForm(.dilution)
        #expect(form.suggestion(for: try line(.stockConcentration, of: form), from: .saved(in: defaults)) == nil)
        for field in [Field.stockConcentration, .startConcentration, .opticalDensity, .a260, .colonies, .liveCells, .cellDensity, .sequence, .dnaConcentration] {
            for calculator in Calculator.allCases { #expect(!calculator.hasHabit(field), "\(calculator) \(field)") }
        }
    }

    @Test func onlyFinishedCalculationsCount() throws {
        var form = try dilution()
        form.setText("", for: .stockConcentration)
        learn(form)
        #expect(Habits.saved(in: defaults).isEmpty)
    }

    @Test func turnedOffItCountsNothingAndClearingForgets() throws {
        defaults.set(true, forKey: Habits.offKey)
        learn(try dilution())
        #expect(Habits.saved(in: defaults).isEmpty)
        defaults.set(false, forKey: Habits.offKey)
        learn(try dilution())
        #expect(!Habits.saved(in: defaults).isEmpty)
        Habits.forget(in: defaults)
        #expect(Habits.saved(in: defaults).isEmpty)
    }

    @Test func eachReagentHasItsOwn() throws {
        var form = CalculatorForm(.antibiotic)
        form.pick("ampicillin")
        for (field, symbol, number) in [(Field.stockConcentration, "mg/mL", "100"), (.targetConcentration, "µg/mL", "80"), (.finalVolume, "mL", "10")] {
            let line = try line(field, of: form)
            form.setUnit(try #require(line.units.first { $0.symbol == symbol }), for: line)
            form.setText(number, for: field)
        }
        learn(form)
        var next = CalculatorForm(.antibiotic)
        next.pick("kanamycin")
        #expect(next.suggestion(for: try line(.targetConcentration, of: next), from: .saved(in: defaults)) == nil)
        next.pick("ampicillin")
        #expect(next.suggestion(for: try line(.targetConcentration, of: next), from: .saved(in: defaults))?.value.number == 80)
    }

    /// Another kind of concentration would empty the stock that was just typed.
    @Test func itNeverPushesOutWhatIsTyped() throws {
        learn(try dilution())
        var form = CalculatorForm(.dilution)
        let (stock, target) = (try line(.stockConcentration, of: form), try line(.targetConcentration, of: form))
        form.setUnit(try #require(stock.units.first { $0.symbol == "mg/mL" }), for: stock)
        #expect(form.suggestion(for: target, from: .saved(in: defaults)) != nil)
        form.setText("100", for: .stockConcentration)
        #expect(form.suggestion(for: target, from: .saved(in: defaults)) == nil)
    }
}
