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
        // 5 µg/µL is as strong as 5 mg/mL, so the volume that was said decides which one it is.
        let words = measurement.unit.lowercased().split { $0 == " " || $0 == "/" }
        let isPerVolume = measurement.unit.contains("/") || words.contains("per")
        let volume = isPerVolume ? words.last.flatMap { volumes[String($0)] } : "/mL"
        guard let volume else { return .none }
        let units = LabelConcentration.Unit.allCases.filter { unit in
            // Only the units per volume end in L.
            guard !unit.rawValue.hasSuffix("L") || unit.rawValue.hasSuffix(volume) else { return false }
            guard ![.percentWeightVolume, .percentVolumeVolume].contains(unit),
                let label = try? LabelConcentration(measurement.number, unit)
            else { return false }
            return measurement.candidates.contains { isSame($0, label.value) }
        }
        guard units.count == 1, let label = try? LabelConcentration(measurement.number, units[0]) else { return .none }
        return .label(label)
    }

    private static let volumes: [String: String] = {
        let words = [
            "/mL": ["ml", "mil", "mils", "mill", "mills", "milliliter", "milliliters", "millilitre", "millilitres"],
            // The two signs for micro look the same and are different characters.
            "/µL": ["\u{00B5}l", "\u{03BC}l", "ul", "microliter", "microliters", "microlitre", "microlitres", "mike", "mikes"],
            "/L": ["l", "liter", "liters", "litre", "litres"],
        ]
        return Dictionary(uniqueKeysWithValues: words.flatMap { unit, names in names.map { ($0, unit) } })
    }()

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
