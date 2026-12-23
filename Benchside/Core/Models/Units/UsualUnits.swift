import Foundation

/// The units a lab writes things in. A calculator starts with them where it offers them. A unit picked
/// on a calculator itself always wins there.
struct UsualUnits: Codable, Equatable, Sendable {
    /// The symbols, such as "µL". Nil leaves it to the calculator.
    var volume: String?
    var concentration: String?
    var mass: String?

    static let volumes: [Volume.Unit] = [.microliters, .milliliters]
    static let massConcentrations: [MassConcentration.Unit] = [.milligramsPerMilliliter, .microgramsPerMilliliter]
    static let molarConcentrations: [MolarConcentration.Unit] = [.molar, .millimolar, .micromolar, .nanomolar]
    static let masses: [Mass.Unit] = [.grams, .milligrams, .micrograms, .nanograms]

    func has(_ symbol: String) -> Bool { [volume, concentration, mass].contains(symbol) }

    // MARK: Saving

    private static let key = "usualUnits"

    static func saved(in defaults: UserDefaults = .standard) -> UsualUnits {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(UsualUnits.self, from: $0) } ?? UsualUnits()
    }

    func save(to defaults: UserDefaults = .standard) { defaults.set(try? JSONEncoder().encode(self), forKey: Self.key) }
}
