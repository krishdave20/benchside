/// What a calculator returns: a typed answer, plus a record for the session log.
struct Calculation<Output: Sendable>: Sendable {
    let output: Output
    let record: CalculationRecord

    /// Fails if any result overflowed, so an infinite answer never reaches the bench.
    init(
        _ kind: CalculationKind, output: Output, inputs: [RecordedItem], formula: String,
        results: [RecordedItem], warnings: [CalculationWarning] = []
    ) throws {
        for item in results where !item.value.isFinite {
            throw CalculationError.notFinite(item.field)
        }
        self.output = output
        record = CalculationRecord(
            kind: kind, inputs: inputs, formula: formula, results: results, warnings: warnings)
    }
}

/// Everything the log needs to show what was made. It holds unrounded values.
struct CalculationRecord: Hashable, Codable, Sendable {
    let kind: CalculationKind
    let inputs: [RecordedItem]
    let formula: String
    let results: [RecordedItem]
    let warnings: [CalculationWarning]

    /// The same record, with a note of where one input came from.
    func naming(source: String, of field: Field) -> CalculationRecord {
        let inputs = inputs.map { item in
            item.field == field
                ? RecordedItem(field, item.value, name: item.name, isEstimate: item.isEstimate, source: source) : item
        }
        return CalculationRecord(kind: kind, inputs: inputs, formula: formula, results: results, warnings: warnings)
    }
}

struct RecordedItem: Hashable, Codable, Sendable {
    let field: Field
    /// Tells apart items that share a field, such as the parts of a master mix.
    let name: String?
    let value: RecordedValue
    let isEstimate: Bool
    /// Where a constant came from, or which saved bottle. Nil for numbers the user typed.
    let source: String?

    init(_ field: Field, _ value: RecordedValue, name: String? = nil, isEstimate: Bool = false, source: String? = nil) {
        self.field = field
        self.name = name
        self.value = value
        self.isEstimate = isEstimate
        self.source = source
    }

    init(_ field: Field, _ quantity: some Quantity, name: String? = nil, isEstimate: Bool = false, source: String? = nil) {
        self.init(field, quantity.recorded, name: name, isEstimate: isEstimate, source: source)
    }
}

enum CalculationKind: String, Codable, Sendable, CaseIterable {
    case dilution, workingConcentration, molarity, percentSolution, agaroseGel
    case serialDilution, masterMix, recipe
    case centrifuge, cultureDensity, growth
    case hemocytometer, colonyCount, transformationEfficiency
    case seeding, split
    case absorbance, nucleicAcidAmount, ligation, digest
    case meltingTemperature, primerResuspension, primerTools
    // Bench tools. They go in the same record.
    case plateMap, rotorBalance, benchMath, count
}

extension RecordedValue {
    /// The typed quantity inside, or nil for plain numbers and text.
    var quantity: (any Quantity)? {
        switch self {
        case .ratio, .percent, .count, .text: nil
        case .volume(let q): q
        case .mass(let q): q
        case .amount(let q): q
        case .time(let q): q
        case .length(let q): q
        case .area(let q): q
        case .massConcentration(let q): q
        case .molarConcentration(let q): q
        case .foldConcentration(let q): q
        case .percentWeightVolume(let q): q
        case .percentVolumeVolume(let q): q
        case .opticalDensity(let q): q
        case .cellDensity(let q): q
        case .activityConcentration(let q): q
        case .speed(let q): q
        case .force(let q): q
        case .molarMass(let q): q
        case .temperature(let q): q
        case .absorbance(let q): q
        case .massExtinction(let q): q
        case .sequenceLength(let q): q
        case .enzymeActivity(let q): q
        case .surfaceDensity(let q): q
        case .colonyDensity(let q): q
        case .coloniesPerMass(let q): q
        case .growthRate(let q): q
        case .dilutionFactor(let q): q
        }
    }

    var isFinite: Bool {
        switch self {
        case .ratio(let value), .percent(let value): value.isFinite
        default: quantity?.baseValue.isFinite ?? true
        }
    }
}
