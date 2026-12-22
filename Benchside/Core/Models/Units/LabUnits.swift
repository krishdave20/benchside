// Units that belong to one instrument or technique.

struct RotationalSpeed: Quantity {
    enum Unit: String, QuantityUnit {
        case rpm = "rpm"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .speed(self) }
}

struct CentrifugalForce: Quantity {
    enum Unit: String, QuantityUnit {
        case timesGravity = "× g"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .force(self) }
}

struct MolarMass: Quantity {
    enum Unit: String, QuantityUnit {
        case gramsPerMole = "g/mol"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .molarMass(self) }
}

struct Temperature: Quantity {
    enum Unit: String, QuantityUnit {
        case celsius = "°C"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .temperature(self) }
}

struct Absorbance: Quantity {
    enum Unit: String, QuantityUnit {
        case au = "A"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .absorbance(self) }
}

/// How strongly a protein absorbs, by mass.
struct MassExtinction: Quantity {
    enum Unit: String, QuantityUnit {
        case milliliterPerMilligramCentimeter = "mL/(mg·cm)"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .massExtinction(self) }
}

/// Length of a sequence: base pairs if double stranded, bases if single.
struct SequenceLength: Quantity {
    enum Unit: String, QuantityUnit {
        case bases = "bp"
        case kilobases = "kb"

        var scale: Double {
            switch self {
            case .bases: 1
            case .kilobases: 1000
            }
        }
    }
    let baseValue: Double
    var recorded: RecordedValue { .sequenceLength(self) }
}

struct EnzymeActivity: Quantity {
    enum Unit: String, QuantityUnit {
        case units = "U"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .enzymeActivity(self) }
}

struct SurfaceDensity: Quantity {
    enum Unit: String, QuantityUnit {
        case perSquareCentimeter = "cells/cm²"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .surfaceDensity(self) }
}

struct ColonyDensity: Quantity {
    enum Unit: String, QuantityUnit {
        case perMilliliter = "CFU/mL"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .colonyDensity(self) }
}

struct ColoniesPerMass: Quantity {
    enum Unit: String, QuantityUnit {
        case perMicrogram = "CFU/µg"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .coloniesPerMass(self) }
}

struct GrowthRate: Quantity {
    enum Unit: String, QuantityUnit {
        case perHour = "/h"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .growthRate(self) }
}

/// How many times something was diluted. A 10⁻⁵ dilution is a factor of 100,000, so this is
/// never less than 1. Calculators reject a smaller number, which catches the usual mix-up.
struct DilutionFactor: Quantity {
    enum Unit: String, QuantityUnit {
        case fold = "-fold"
        var scale: Double { 1 }
    }
    let baseValue: Double
    var recorded: RecordedValue { .dilutionFactor(self) }

    /// Not diluted.
    static let none = DilutionFactor(baseValue: 1)
}
