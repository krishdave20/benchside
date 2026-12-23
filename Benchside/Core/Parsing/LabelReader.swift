/// Reads a concentration the way a label says it. The unit is never converted, because it has to
/// match what is written on the bottle.
enum LabelReader {
    enum Reading: Hashable {
        case label(LabelConcentration)
        /// "Ten percent" can be by weight or by volume.
        case percent(Double)
        /// Not a concentration, or not in a unit that labels have.
        case none
    }

    static func read(_ element: Element, isVolume: Bool? = nil) -> Reading {
        guard let measurement = element.measurement else { return .none }
        if case .percent(let number)? = measurement.candidates.first {
            guard let isVolume else { return .percent(number) }
            return (try? LabelConcentration(number, isVolume ? .percentVolumeVolume : .percentWeightVolume))
                .map(Reading.label) ?? .none
        }
        // 5 µg/µL is as strong as 5 mg/mL, but that is not what the label says.
        let words = measurement.unit.lowercased().split { $0 == " " || $0 == "/" }
        let isPerVolume = measurement.unit.contains("/") || words.contains("per")
        guard !isPerVolume || words.last.map({ milliliters.contains(String($0)) }) ?? false else { return .none }
        let units = LabelConcentration.Unit.allCases.filter { unit in
            guard ![.percentWeightVolume, .percentVolumeVolume].contains(unit),
                let label = try? LabelConcentration(measurement.number, unit)
            else { return false }
            return measurement.candidates.contains { isSame($0, label.value) }
        }
        guard units.count == 1, let label = try? LabelConcentration(measurement.number, units[0]) else { return .none }
        return .label(label)
    }

    private static let milliliters: Set = [
        "ml", "mil", "mils", "mill", "mills", "milliliter", "milliliters", "millilitre", "millilitres",
    ]

    private static func isSame(_ a: RecordedValue, _ b: RecordedValue) -> Bool {
        func close(_ x: Double, _ y: Double) -> Bool { abs(x - y) <= 1e-9 * max(abs(x), abs(y)) }
        return switch (a, b) {
        case (.massConcentration(let x), .massConcentration(let y)): close(x.baseValue, y.baseValue)
        case (.molarConcentration(let x), .molarConcentration(let y)): close(x.baseValue, y.baseValue)
        case (.foldConcentration(let x), .foldConcentration(let y)): close(x.baseValue, y.baseValue)
        default: false
        }
    }
}
