/// One unit offered beside a number field. It turns the typed number into a typed quantity, so
/// the unit can never come apart from the number.
struct UnitChoice: Hashable, Identifiable, Sendable {
    let symbol: String
    /// The kind of quantity. Stock and target have to be of the same kind.
    let kind: String
    let value: @Sendable (Double) -> RecordedValue

    var id: String { symbol }

    // Written by hand because a closure cannot be compared.
    static func == (a: UnitChoice, b: UnitChoice) -> Bool { a.symbol == b.symbol && a.kind == b.kind }
    func hash(into hasher: inout Hasher) { hasher.combine(symbol) }

    /// `UnitChoice.of(Volume.self, .milliliters, .liters)`. The first one is selected at the start.
    static func of<Q: Quantity>(_: Q.Type, _ units: Q.Unit...) -> [UnitChoice] {
        units.map { unit in
            UnitChoice(symbol: unit.rawValue, kind: String(describing: Q.self)) { Q($0, unit).recorded }
        }
    }

    static let volumes = of(Volume.self, .milliliters, .microliters, .liters)
    static let smallVolumes = of(Volume.self, .microliters, .milliliters)
    static let smallMasses = of(Mass.self, .nanograms, .micrograms, .picograms)
    static let massConcentrations = of(
        MassConcentration.self, .milligramsPerMilliliter, .microgramsPerMilliliter, .nanogramsPerMilliliter,
        .microgramsPerMicroliter, .nanogramsPerMicroliter, .gramsPerLiter)
    static let activityConcentrations = of(ActivityConcentration.self, .unitsPerMicroliter, .unitsPerMilliliter)
    static let molarConcentrations = of(MolarConcentration.self, .millimolar, .molar, .micromolar, .nanomolar)
    static let anyConcentration =
        of(FoldConcentration.self, .fold) + molarConcentrations + massConcentrations
        + of(PercentWeightVolume.self, .percent) + of(PercentVolumeVolume.self, .percent)
        + activityConcentrations
    static let lengths = of(SequenceLength.self, .bases, .kilobases)
    static let od = of(OpticalDensity.self, .od600)
    static let fold = of(DilutionFactor.self, .fold)
}
