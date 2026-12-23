/// A number with its dimensions, for a line of math where the kind of result is not known yet.
/// It turns back into a typed quantity at the end, or is refused.
struct Measure: Hashable, Sendable {
    /// How often each base unit is multiplied in. Milliliters per minute is liters 1, seconds −1.
    struct Dimensions: Hashable, Sendable {
        var liters = 0, grams = 0, moles = 0, seconds = 0, meters = 0

        static let none = Dimensions()

        static func + (a: Self, b: Self) -> Self {
            Self(
                liters: a.liters + b.liters, grams: a.grams + b.grams, moles: a.moles + b.moles,
                seconds: a.seconds + b.seconds, meters: a.meters + b.meters)
        }

        static prefix func - (a: Self) -> Self {
            Self(liters: -a.liters, grams: -a.grams, moles: -a.moles, seconds: -a.seconds, meters: -a.meters)
        }
    }

    var value: Double
    var dimensions = Dimensions.none

    /// Nil for something the app has no type for, such as liters times liters.
    var recorded: RecordedValue? {
        switch dimensions {
        case .none: .ratio(value)
        case Dimensions(liters: 1): .volume(Volume(baseValue: value))
        case Dimensions(grams: 1): .mass(Mass(baseValue: value))
        case Dimensions(moles: 1): .amount(Amount(baseValue: value))
        case Dimensions(seconds: 1): .time(TimeSpan(baseValue: value))
        case Dimensions(meters: 1): .length(Length(baseValue: value))
        case Dimensions(liters: -1, grams: 1): .massConcentration(MassConcentration(baseValue: value))
        case Dimensions(liters: -1, moles: 1): .molarConcentration(MolarConcentration(baseValue: value))
        case Dimensions(grams: 1, moles: -1): .molarMass(MolarMass(baseValue: value))
        default: nil
        }
    }
}

/// A unit somebody can type in a line of math.
struct MathUnit: Hashable, Sendable {
    /// As it is written on screen.
    let symbol: String
    let scale: Double
    let dimensions: Measure.Dimensions

    /// Capitals count, because mM and MM are not the same thing. A bare "m" is left out: people mean
    /// meters, minutes or molar by it.
    static func named(_ text: String) -> MathUnit? {
        // Two characters look like µ, and "u" is what a keyboard has.
        let parts = text.replacingOccurrences(of: "\u{03BC}", with: "µ").components(separatedBy: "/")
        return all[parts.map { aliases[$0] ?? $0 }.joined(separator: "/")]
    }

    private static let aliases = [
        "l": "L", "ml": "mL", "ul": "µL", "uL": "µL", "µl": "µL", "nl": "nL", "ug": "µg", "umol": "µmol", "uM": "µM",
        "sec": "s", "mins": "min", "hr": "h", "hrs": "h",
    ]

    private static let all: [String: MathUnit] = {
        var units: [String: MathUnit] = [:]
        func add<Q: Quantity>(_: Q.Type, _ dimensions: Measure.Dimensions) {
            for unit in Q.Unit.allCases {
                units[unit.rawValue] = MathUnit(symbol: unit.rawValue, scale: unit.scale, dimensions: dimensions)
            }
        }
        add(Volume.self, .init(liters: 1))
        add(Mass.self, .init(grams: 1))
        add(Amount.self, .init(moles: 1))
        add(TimeSpan.self, .init(seconds: 1))
        add(Length.self, .init(meters: 1))
        add(MassConcentration.self, .init(liters: -1, grams: 1))
        add(MolarConcentration.self, .init(liters: -1, moles: 1))
        add(MolarMass.self, .init(grams: 1, moles: -1))
        units["m"] = nil
        return units
    }()
}
