// The different things people call concentration. Each is its own type.

/// Base unit: grams per liter, which is the same as mg/mL.
struct MassConcentration: Concentration {
    enum Unit: String, QuantityUnit {
        case gramsPerLiter = "g/L"
        case milligramsPerMilliliter = "mg/mL"
        case microgramsPerMicroliter = "µg/µL"
        case microgramsPerMilliliter = "µg/mL"
        case nanogramsPerMicroliter = "ng/µL"
        case nanogramsPerMilliliter = "ng/mL"

        var scale: Double {
            switch self {
            case .gramsPerLiter, .milligramsPerMilliliter, .microgramsPerMicroliter: 1
            case .microgramsPerMilliliter, .nanogramsPerMicroliter: 1e-3
            case .nanogramsPerMilliliter: 1e-6
            }
        }
    }
    let baseValue: Double
    var recorded: RecordedValue { .massConcentration(self) }
}

/// Base unit: moles per liter.
struct MolarConcentration: Concentration {
    enum Unit: String, QuantityUnit {
        case molar = "M"
        case millimolar = "mM"
        case micromolar = "µM"
        case nanomolar = "nM"
        case picomolar = "pM"

        var scale: Double {
            switch self {
            case .molar: 1
            case .millimolar: 1e-3
            case .micromolar: 1e-6
            case .nanomolar: 1e-9
            case .picomolar: 1e-12
            }
        }
    }
    let baseValue: Double
    var recorded: RecordedValue { .molarConcentration(self) }
}

/// Strength relative to the working solution, as in "100X amp" or "10X buffer".
struct FoldConcentration: Concentration {
    enum Unit: String, QuantityUnit {
        case fold = "X"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .foldConcentration(self) }
}

/// Grams per 100 mL. Base unit: percent.
struct PercentWeightVolume: Concentration {
    enum Unit: String, QuantityUnit {
        case percent = "% w/v"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .percentWeightVolume(self) }
}

/// Milliliters per 100 mL. Base unit: percent.
struct PercentVolumeVolume: Concentration {
    enum Unit: String, QuantityUnit {
        case percent = "% v/v"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .percentVolumeVolume(self) }
}

/// Optical density at 600 nm. Dilutes like a concentration while the reading is linear.
struct OpticalDensity: Concentration {
    enum Unit: String, QuantityUnit {
        case od600 = "OD600"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .opticalDensity(self) }
}

/// Cells in suspension. Base unit: cells per milliliter.
struct CellDensity: Concentration {
    enum Unit: String, QuantityUnit {
        case perMilliliter = "cells/mL"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .cellDensity(self) }
}

/// Enzyme units per volume. Base unit: U/µL.
struct ActivityConcentration: Concentration {
    enum Unit: String, QuantityUnit {
        case unitsPerMicroliter = "U/µL"
        case unitsPerMilliliter = "U/mL"

        var scale: Double {
            switch self {
            case .unitsPerMicroliter: 1
            case .unitsPerMilliliter: 1e-3
            }
        }
    }
    let baseValue: Double
    var recorded: RecordedValue { .activityConcentration(self) }
}
