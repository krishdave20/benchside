/// A concentration the way the label on a bottle says it. "5000 µg/mL" stays that, because it
/// has to match what is written on the tube. `value` is the typed quantity for the math.
struct LabelConcentration: Hashable, Codable, Sendable {
    enum Unit: String, Codable, CaseIterable, Sendable {
        case milligramsPerMilliliter = "mg/mL"
        case microgramsPerMilliliter = "µg/mL"
        case nanogramsPerMilliliter = "ng/mL"
        // The same strengths under other names. A label that says 5 µg/µL keeps saying that.
        case microgramsPerMicroliter = "µg/µL"
        case nanogramsPerMicroliter = "ng/µL"
        case gramsPerLiter = "g/L"
        // How strong an enzyme is.
        case unitsPerMicroliter = "U/µL"
        case unitsPerMilliliter = "U/mL"
        case molar = "M"
        case millimolar = "mM"
        case micromolar = "µM"
        case nanomolar = "nM"
        case fold = "X"
        case percentWeightVolume = "% w/v"
        case percentVolumeVolume = "% v/v"
    }

    enum Problem: Error, Hashable { case notPositive, overOneHundredPercent }

    let number: Double
    let unit: Unit

    init(_ number: Double, _ unit: Unit) throws {
        guard number.isFinite, number > 0 else { throw Problem.notPositive }
        // More liquid than there is solution cannot be right. By weight, over 100 can be.
        guard unit != .percentVolumeVolume || number <= 100 else { throw Problem.overOneHundredPercent }
        self.number = number
        self.unit = unit
    }

    /// Goes through the same checks, so a damaged file cannot bring back a zero.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(values.decode(Double.self, forKey: .number), values.decode(Unit.self, forKey: .unit))
    }

    var value: RecordedValue {
        switch unit {
        case .milligramsPerMilliliter: MassConcentration(number, .milligramsPerMilliliter).recorded
        case .microgramsPerMilliliter: MassConcentration(number, .microgramsPerMilliliter).recorded
        case .nanogramsPerMilliliter: MassConcentration(number, .nanogramsPerMilliliter).recorded
        case .microgramsPerMicroliter: MassConcentration(number, .microgramsPerMicroliter).recorded
        case .nanogramsPerMicroliter: MassConcentration(number, .nanogramsPerMicroliter).recorded
        case .gramsPerLiter: MassConcentration(number, .gramsPerLiter).recorded
        case .unitsPerMicroliter: ActivityConcentration(number, .unitsPerMicroliter).recorded
        case .unitsPerMilliliter: ActivityConcentration(number, .unitsPerMilliliter).recorded
        case .molar: MolarConcentration(number, .molar).recorded
        case .millimolar: MolarConcentration(number, .millimolar).recorded
        case .micromolar: MolarConcentration(number, .micromolar).recorded
        case .nanomolar: MolarConcentration(number, .nanomolar).recorded
        case .fold: FoldConcentration(number, .fold).recorded
        case .percentWeightVolume: PercentWeightVolume(number, .percent).recorded
        case .percentVolumeVolume: PercentVolumeVolume(number, .percent).recorded
        }
    }
}
