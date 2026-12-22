// Volume, mass, amount, time, length and area.

/// Base unit: liters.
struct Volume: Quantity {
    enum Unit: String, QuantityUnit {
        case liters = "L"
        case milliliters = "mL"
        case microliters = "µL"
        case nanoliters = "nL"

        var scale: Double {
            switch self {
            case .liters: 1
            case .milliliters: 1e-3
            case .microliters: 1e-6
            case .nanoliters: 1e-9
            }
        }
    }
    let baseValue: Double
    var recorded: RecordedValue { .volume(self) }
}

/// Base unit: grams.
struct Mass: Quantity {
    enum Unit: String, QuantityUnit {
        case kilograms = "kg"
        case grams = "g"
        case milligrams = "mg"
        case micrograms = "µg"
        case nanograms = "ng"
        case picograms = "pg"

        var scale: Double {
            switch self {
            case .kilograms: 1e3
            case .grams: 1
            case .milligrams: 1e-3
            case .micrograms: 1e-6
            case .nanograms: 1e-9
            case .picograms: 1e-12
            }
        }
    }
    let baseValue: Double
    var recorded: RecordedValue { .mass(self) }
}

/// Amount of substance. Base unit: moles.
struct Amount: Quantity {
    enum Unit: String, QuantityUnit {
        case moles = "mol"
        case millimoles = "mmol"
        case micromoles = "µmol"
        case nanomoles = "nmol"
        case picomoles = "pmol"
        case femtomoles = "fmol"

        var scale: Double {
            switch self {
            case .moles: 1
            case .millimoles: 1e-3
            case .micromoles: 1e-6
            case .nanomoles: 1e-9
            case .picomoles: 1e-12
            case .femtomoles: 1e-15
            }
        }
    }
    let baseValue: Double
    var recorded: RecordedValue { .amount(self) }
}

/// A length of time. Base unit: seconds. Swift already has a type called `Duration`.
struct TimeSpan: Quantity {
    enum Unit: String, QuantityUnit {
        case seconds = "s"
        case minutes = "min"
        case hours = "h"
        case days = "d"

        var scale: Double {
            switch self {
            case .seconds: 1
            case .minutes: 60
            case .hours: 3600
            case .days: 86_400
            }
        }
    }
    let baseValue: Double
    var recorded: RecordedValue { .time(self) }
}

/// Base unit: meters.
struct Length: Quantity {
    enum Unit: String, QuantityUnit {
        case meters = "m"
        case centimeters = "cm"
        case millimeters = "mm"

        var scale: Double {
            switch self {
            case .meters: 1
            case .centimeters: 1e-2
            case .millimeters: 1e-3
            }
        }
    }
    let baseValue: Double
    var recorded: RecordedValue { .length(self) }
}

/// Base unit: square centimeters, the unit printed on culture vessels.
struct Area: Quantity {
    enum Unit: String, QuantityUnit {
        case squareCentimeters = "cm²"
        case squareMillimeters = "mm²"

        var scale: Double {
            switch self {
            case .squareCentimeters: 1
            case .squareMillimeters: 1e-2
            }
        }
    }
    let baseValue: Double
    var recorded: RecordedValue { .area(self) }
}
