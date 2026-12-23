import Lexicon

/// A calculation someone asked for, with the inputs that were said and the ones still needed.
///
/// `inputs` is nil until nothing is missing. To fill a gap, ask for `missing.first` and pass
/// the reply to `IntentParser.answer(_:to:)`.
struct CalculationRequest: Hashable, Sendable {
    let kind: CalculationKind
    var reagent: Term?
    /// The salt or hydrate, by its name in the lexicon.
    var form: String?
    /// What was said, with its unit. It never holds a value whose unit is in doubt.
    var known: [RecordedItem] = []
    /// Percentages that may be w/v or v/v.
    var untypedPercents: [UntypedPercent] = []

    subscript(field: Field) -> RecordedValue? {
        known.first { $0.field == field }?.value
    }

    /// In the order to ask for them.
    var missing: [MissingInput] {
        var missing: [MissingInput] = []
        if !untypedPercents.isEmpty { missing.append(.percentType) }
        if kind == .molarity {
            let forms = reagent?.chemicalForms ?? []
            if forms.isEmpty, self[.molarMass] == nil {
                missing.append(.field(.molarMass))
            } else if forms.count > 1, form == nil {
                missing.append(.chemicalForm(options: forms.map(\.name)))
            }
        }
        let untyped = untypedPercents.map(\.field)
        return missing
            + requiredFields.filter { self[$0] == nil && !untyped.contains($0) }.map { .field($0) }
    }

    private var requiredFields: [Field] {
        switch kind {
        case .dilution:
            if self[.stockVolume] == nil { return [.stockConcentration, .targetConcentration, .finalVolume] }
            let other: Field = self[.targetConcentration] == nil ? .finalVolume : .targetConcentration
            return [.stockConcentration, .stockVolume, other]
        case .workingConcentration:
            let hasPreset = AntibioticPreset.all.contains { $0.reagent == reagent?.canonical }
            return [.stockConcentration] + (hasPreset ? [] : [.targetConcentration]) + [.finalVolume]
        case .molarity:
            if self[.mass] == nil { return [.concentration, .volume] }
            return [.mass, self[.concentration] == nil ? .volume : .concentration]
        case .percentSolution, .agaroseGel: return [.percent, .volume]
        case .serialDilution: return [.startConcentration, .dilutionFactor, .wellCount, .volumePerWell]
        case .masterMix: return [.reactions, .components]
        case .centrifuge: return [self[.force] == nil ? .speed : .force, .rotorRadius]
        case .cultureDensity:
            if self[.targetOpticalDensity] == nil, self[.finalVolume] == nil { return [.opticalDensity] }
            return [.opticalDensity, .targetOpticalDensity, .finalVolume]
        case .growth: return [.firstReading, .secondReading, .elapsedTime]
        case .colonyCount: return [.colonies, .dilutionFactor, .volumePlated]
        case .split: return [.suspensionVolume, .splitRatio, .finalVolume]
        case .primerResuspension: return [.amount, .targetConcentration]
        case .recipe, .hemocytometer, .transformationEfficiency, .seeding, .absorbance,
            .nucleicAcidAmount, .ligation, .digest, .meltingTemperature, .primerTools, .plateMap, .rotorBalance, .benchMath, .count:
            // The parser never makes these. They have too many inputs to say in one go.
            return []
        }
    }
}

struct UntypedPercent: Hashable, Sendable {
    let field: Field
    let value: Double
}

/// One thing to ask for.
enum MissingInput: Hashable, Sendable {
    case field(Field)
    /// Which salt or hydrate is in the bottle.
    case chemicalForm(options: [String])
    /// Weight per volume, or volume per volume.
    case percentType

    /// A short stable name, for looking up the question in the string files.
    var name: String {
        switch self {
        case .field(let field): field.rawValue
        case .chemicalForm: "chemicalForm"
        case .percentType: "percentType"
        }
    }
}
