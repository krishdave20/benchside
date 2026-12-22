struct MixComponent: Hashable, Sendable {
    let name: String
    let volumePerReaction: Volume
    /// True for template and anything else that differs between tubes. It stays out of the mix.
    var isAddedPerTube = false
}

struct MasterMixPlan: Hashable, Sendable {
    struct Total: Hashable, Sendable {
        let name: String
        let volume: Volume
    }
    let totals: [Total]
    let totalMix: Volume
    let mixPerTube: Volume
}

enum MasterMix {
    /// Extra mix, to cover what stays in the tube and the tips.
    enum Overage: Hashable, Sendable {
        case percent(Double)
        case extraReactions(Double)
        case deadVolume(Volume)

        fileprivate var number: Double {
            switch self {
            case .percent(let value), .extraReactions(let value): value
            case .deadVolume(let volume): volume.baseValue
            }
        }

        fileprivate var recorded: RecordedItem {
            switch self {
            case .percent(let value): RecordedItem(.overage, .percent(value))
            case .extraReactions(let value): RecordedItem(.overage, .ratio(value), name: "reactions")
            case .deadVolume(let volume): RecordedItem(.overage, volume)
            }
        }
    }

    static func plan(
        components: [MixComponent], reactions: Int, overage: Overage,
        pipetting: PipettingSettings = .appDefault
    ) throws -> Calculation<MasterMixPlan> {
        try Check.positive(reactions, .reactions)
        try Check.notNegative(overage.number, .overage)
        for component in components {
            try Check.positive(component.volumePerReaction, .componentVolume)
        }
        let shared = components.filter { !$0.isAddedPerTube }
        let perTube = components.filter(\.isAddedPerTube)
        guard !shared.isEmpty else { throw CalculationError.emptyList(.components) }

        let mixPerTube = shared.map(\.volumePerReaction).reduce(Volume(0, .liters), +)
        let count = Double(reactions)
        let portions =
            switch overage {
            case .percent(let percent): count * (1 + percent / 100)
            case .extraReactions(let extra): count + extra
            case .deadVolume(let dead): count + dead / mixPerTube
            }
        let plan = MasterMixPlan(
            totals: shared.map { .init(name: $0.name, volume: $0.volumePerReaction * portions) },
            totalMix: mixPerTube * portions, mixPerTube: mixPerTube)

        return try Calculation(
            .masterMix, output: plan,
            inputs: components.map {
                RecordedItem($0.isAddedPerTube ? .addedPerTube : .componentVolume, $0.volumePerReaction, name: $0.name)
            } + [RecordedItem(.reactions, .count(reactions)), overage.recorded],
            formula: Formula.masterMix,
            results: plan.totals.map { RecordedItem(.componentVolume, $0.volume, name: $0.name) }
                + [RecordedItem(.totalMix, plan.totalMix), RecordedItem(.mixPerTube, mixPerTube)],
            warnings: pipetting.warnings(
                for: plan.totals.map { (.componentVolume, $0.name, $0.volume) }
                    + [(.mixPerTube, nil, mixPerTube)]
                    + perTube.map { (.addedPerTube, $0.name, $0.volumePerReaction) }))
    }
}
