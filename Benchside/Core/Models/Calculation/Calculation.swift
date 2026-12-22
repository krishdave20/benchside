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
}

struct RecordedItem: Hashable, Codable, Sendable {
    let field: Field
    /// Tells apart items that share a field, such as the parts of a master mix.
    let name: String?
    let value: RecordedValue
    let isEstimate: Bool
    /// Where a constant came from. Nil for numbers the user gave.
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
    case meltingTemperature, primerResuspension
}

extension RecordedValue {
    /// Each case holds a different type, so this reads the number through the shared protocol.
    private var number: Double? {
        switch self {
        case .ratio(let value), .percent(let value): value
        case .count, .text: nil
        case .volume(let q): q.baseValue
        case .mass(let q): q.baseValue
        case .amount(let q): q.baseValue
        case .time(let q): q.baseValue
        case .length(let q): q.baseValue
        case .area(let q): q.baseValue
        case .massConcentration(let q): q.baseValue
        case .molarConcentration(let q): q.baseValue
        case .foldConcentration(let q): q.baseValue
        case .percentWeightVolume(let q): q.baseValue
        case .percentVolumeVolume(let q): q.baseValue
        case .opticalDensity(let q): q.baseValue
        case .cellDensity(let q): q.baseValue
        case .activityConcentration(let q): q.baseValue
        case .speed(let q): q.baseValue
        case .force(let q): q.baseValue
        case .molarMass(let q): q.baseValue
        case .temperature(let q): q.baseValue
        case .absorbance(let q): q.baseValue
        case .massExtinction(let q): q.baseValue
        case .sequenceLength(let q): q.baseValue
        case .enzymeActivity(let q): q.baseValue
        case .surfaceDensity(let q): q.baseValue
        case .colonyDensity(let q): q.baseValue
        case .coloniesPerMass(let q): q.baseValue
        case .growthRate(let q): q.baseValue
        case .dilutionFactor(let q): q.baseValue
        }
    }

    var isFinite: Bool { number?.isFinite ?? true }
}
