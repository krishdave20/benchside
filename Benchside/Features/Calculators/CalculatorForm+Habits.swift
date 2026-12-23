import Foundation

/// Suggesting a value that is often used. The person taps it to put it in. It never goes in by itself.
extension CalculatorForm {
    /// Counts the values of a finished calculation. Does nothing while this is turned off.
    func learn(from outcome: Outcome, in defaults: UserDefaults = .standard, locale: Locale = .autoupdatingCurrent) {
        guard case .done = outcome, !defaults.bool(forKey: Habits.offKey) else { return }
        // Read again, because another calculator may have added something since.
        var habits = Habits.saved(in: defaults)
        for line in lines where calculator.hasHabit(line.field) {
            guard let number = NumberEntry.read(text(line.field), locale: locale) else { continue }
            habits.add(.init(number: number, unit: unit(line)?.symbol), for: place(line.field))
        }
        habits.save(to: defaults)
    }

    /// Nil once something is typed, and for a value that would push out what is typed elsewhere.
    func suggestion(for line: FormLine, from habits: Habits) -> Habits.Suggestion? {
        guard calculator.hasHabit(line.field), text(line.field).isBlank,
            let found = habits.suggestion(for: place(line.field)) else { return nil }
        guard let symbol = found.value.unit else { return line.units.isEmpty ? found : nil }
        guard let unit = line.units.first(where: { $0.symbol == symbol }) else { return nil }
        // Stock and target share a kind of concentration, and picking another empties the other field.
        let clashes = calculator.matchedFields.contains(line.field) && lines.contains {
            $0.field != line.field && calculator.matchedFields.contains($0.field) && !text($0.field).isBlank
                && self.unit($0)?.kind != unit.kind
        }
        return clashes ? nil : found
    }

    mutating func use(_ value: Habits.Value, for line: FormLine, locale: Locale = .autoupdatingCurrent) {
        if let unit = line.units.first(where: { $0.symbol == value.unit }) { setUnit(unit, for: line) }
        setText(NumberEntry.text(value.number, locale: locale), for: line.field)
    }

    /// 100 µg/mL is a habit for one antibiotic and not for another, so each reagent counts apart.
    private func place(_ field: Field) -> String {
        [calculator.rawValue, field.rawValue, entries.choice ?? bottle?.name ?? ""].joined(separator: "/")
    }
}

extension Calculator {
    /// Only what a person decides. A reading, a count or the strength of a stock is different each
    /// time, and an old one offered there could pass for the new one.
    func hasHabit(_ field: Field) -> Bool {
        switch field {
        case .finalVolume, .volume, .totalVolume, .volumePerWell, .volumePlated, .outgrowthVolume, .percent,
            .targetConcentration, .concentration, .bufferConcentration, .strandConcentration, .sodium, .wellCount,
            .squaresCounted, .vectorMass, .molarRatio, .rotorRadius, .speed, .force, .targetOpticalDensity,
            .seedingDensity, .growthArea, .splitRatio:
            true
        // Elsewhere these say how a sample was diluted, or how much DNA there was.
        case .dilutionFactor: self == .serialDilution
        case .dnaMass: self == .digest
        default: false
        }
    }
}
