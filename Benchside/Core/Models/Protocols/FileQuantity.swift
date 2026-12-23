import Foundation

/// Quantities as text in a protocol file: a number, a space and a unit, such as "5 mL".
///
/// The units are the ones our unit types already have. Capitals count, since mM and MM or
/// M and m are different things.
enum FileQuantity {
    // Computed, because a stored global of types would have to be proved safe across threads.
    static var amounts: [any Quantity.Type] { [Volume.self, Mass.self, Amount.self, EnzymeActivity.self] }
    static var concentrations: [any Quantity.Type] {
        [
            MolarConcentration.self, MassConcentration.self, FoldConcentration.self, PercentWeightVolume.self,
            PercentVolumeVolume.self, ActivityConcentration.self, CellDensity.self, OpticalDensity.self,
        ]
    }
    private static var all: [any Quantity.Type] {
        amounts + concentrations + [TimeSpan.self, Temperature.self, RotationalSpeed.self, CentrifugalForce.self]
    }

    /// Other ways to type a unit that can only mean one thing.
    private static let spellings = [
        "l": "L", "ml": "mL", "ul": "µL", "uL": "µL", "µl": "µL", "nl": "nL",
        "ug": "µg", "umol": "µmol", "uM": "µM", "x g": "× g",
    ]

    /// Reads a quantity of one of the given types.
    static func read(_ text: String, as types: [any Quantity.Type]) throws(ProtocolFile.Problem) -> any Quantity {
        let parts = text.trimmed.split(maxSplits: 1, whereSeparator: \.isWhitespace)
        guard parts.count == 2 else { throw .noUnit(text) }
        let number = String(parts[0])
        // `Double("nan")` and `Double("0x10")` both work, so check the characters first.
        guard number.allSatisfy({ "0123456789.+-eE".contains($0) }), let value = Double(number), value.isFinite
        else { throw .badNumber(number) }

        let unit = String(parts[1]).trimmed
        // There are two µ characters that look the same: the micro sign, and the Greek letter.
        let symbol = unit.replacingOccurrences(of: "\u{03BC}", with: "\u{00B5}")
            .components(separatedBy: "/").map { spellings[$0] ?? $0 }.joined(separator: "/")
        if let quantity = find(symbol, value, in: types) { return quantity }
        throw find(symbol, value, in: all) == nil ? .unclearUnit(unit) : .wrongUnit(unit)
    }

    private static func find(_ symbol: String, _ value: Double, in types: [any Quantity.Type]) -> (any Quantity)? {
        func make<Q: Quantity>(_: Q.Type) -> (any Quantity)? {
            Q.Unit.allCases.first { $0.rawValue == symbol }.map { Q(value, $0) }
        }
        return types.lazy.compactMap { make($0) }.first
    }

    /// Uses the unit that gives the shortest number, so 300 s is written as 5 min. The text
    /// always reads back as exactly the same quantity.
    static func write<Q: Quantity>(_ quantity: Q) -> String {
        // Twelve digits hide floating point noise. Seventeen are enough for any number.
        for format in ["%.12g", "%.17g"] {
            let exact = Q.Unit.allCases.compactMap { unit -> (number: String, unit: String)? in
                let number = String(format: format, quantity.value(in: unit))
                guard let value = Double(number), Q(value, unit) == quantity else { return nil }
                return (number, unit.rawValue)
            }
            if let shortest = exact.min(by: { $0.number.count < $1.number.count }) {
                return "\(shortest.number) \(shortest.unit)"
            }
        }
        // Not reached for finite numbers: every type has a unit with a scale of 1.
        return "\(quantity.baseValue)"
    }
}
