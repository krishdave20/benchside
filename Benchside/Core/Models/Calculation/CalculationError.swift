/// Why a calculator refused. Cases carry the field, so the UI can point at the wrong number.
enum CalculationError: Error, Hashable {
    case notFinite(Field)
    /// Zero or less, where only a positive number makes sense.
    case notPositive(Field)
    case negative(Field)
    case emptyList(Field)
    case targetExceedsStock
    case partExceedsWhole(part: Field, whole: Field)
    case overOneHundredPercent
    /// Dilution factors start at 1. A dilution series needs more than 1.
    case dilutionFactorTooSmall
    case doesNotFitPlate
    /// The second reading is not higher than the first.
    case noGrowth
    case chooseForm(reagent: String, options: [String])
    case noMolecularWeight(reagent: String)
    case noPreset(reagent: String)
    case invalidBase(Character, position: Int)
    case sequenceTooShort
}

/// Input checks shared by the calculators.
enum Check {
    static func positive(_ value: Double, _ field: Field) throws {
        guard value.isFinite else { throw CalculationError.notFinite(field) }
        guard value > 0 else { throw CalculationError.notPositive(field) }
    }

    static func positive(_ quantity: some Quantity, _ field: Field) throws {
        try positive(quantity.baseValue, field)
    }

    static func positive(_ count: Int, _ field: Field) throws {
        guard count > 0 else { throw CalculationError.notPositive(field) }
    }

    static func notNegative(_ value: Double, _ field: Field) throws {
        guard value.isFinite else { throw CalculationError.notFinite(field) }
        guard value >= 0 else { throw CalculationError.negative(field) }
    }

    static func notNegative(_ count: Int, _ field: Field) throws {
        guard count >= 0 else { throw CalculationError.negative(field) }
    }

    static func atLeastOneFold(_ factor: DilutionFactor, _ field: Field) throws {
        try positive(factor, field)
        guard factor.baseValue >= 1 else { throw CalculationError.dilutionFactorTooSmall }
    }

    static func target<C: Concentration>(_ target: C, isWithin stock: C) throws {
        guard !exceeds(target, stock) else { throw CalculationError.targetExceedsStock }
    }

    /// Returns what is left of `whole` after `part`, never below zero. A leftover smaller than
    /// a billionth of the whole is rounding error, so it counts as nothing.
    static func remainder(
        of whole: Volume, _ wholeField: Field, after part: Volume, _ partField: Field
    ) throws -> Volume {
        guard !exceeds(part, whole) else {
            throw CalculationError.partExceedsWhole(part: partField, whole: wholeField)
        }
        let rest = whole - part
        return rest.baseValue > whole.baseValue * 1e-9 ? rest : Volume(0, .liters)
    }

    /// 0.3 mM and 300 µM differ in the last digit once stored, so a difference that small
    /// does not count.
    private static func exceeds<Q: Quantity>(_ a: Q, _ b: Q) -> Bool {
        a.baseValue > b.baseValue * (1 + 1e-9)
    }
}
