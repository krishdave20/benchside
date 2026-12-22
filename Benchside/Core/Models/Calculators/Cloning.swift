enum Ligation {
    /// `insertsPerVector` is the molar ratio: 3 means three inserts for each vector.
    static func insertMass(
        vectorMass: Mass, vectorLength: SequenceLength, insertLength: SequenceLength,
        insertsPerVector: Double
    ) throws -> Calculation<Mass> {
        try Check.positive(vectorMass, .vectorMass)
        try Check.positive(vectorLength, .vectorLength)
        try Check.positive(insertLength, .insertLength)
        try Check.positive(insertsPerVector, .molarRatio)
        let result = vectorMass * (insertLength / vectorLength) * insertsPerVector
        return try Calculation(
            .ligation, output: result,
            inputs: [
                RecordedItem(.vectorMass, vectorMass), RecordedItem(.vectorLength, vectorLength),
                RecordedItem(.insertLength, insertLength),
                RecordedItem(.molarRatio, .ratio(insertsPerVector)),
            ],
            formula: Formula.ligation, results: [RecordedItem(.insertMass, result)])
    }
}

struct EnzymeAddition: Hashable, Sendable {
    let name: String
    let activity: EnzymeActivity
    let stock: ActivityConcentration
}

struct DigestPlan: Hashable, Sendable {
    struct EnzymeVolume: Hashable, Sendable {
        let name: String
        let volume: Volume
    }
    let dna: Volume
    let buffer: Volume
    let enzymes: [EnzymeVolume]
    let water: Volume
}

enum RestrictionDigest {
    /// Brings the buffer to 1X and fills up with water.
    static func plan(
        dnaMass: Mass, dnaConcentration: MassConcentration, enzymes: [EnzymeAddition],
        buffer: FoldConcentration, totalVolume: Volume, pipetting: PipettingSettings = .appDefault
    ) throws -> Calculation<DigestPlan> {
        try Check.positive(dnaMass, .dnaMass)
        try Check.positive(dnaConcentration, .dnaConcentration)
        guard !enzymes.isEmpty else { throw CalculationError.emptyList(.enzymes) }
        for enzyme in enzymes {
            try Check.positive(enzyme.activity, .enzymeActivity)
            try Check.positive(enzyme.stock, .stockConcentration)
        }
        try Check.positive(buffer, .bufferConcentration)
        try Check.target(FoldConcentration(1, .fold), isWithin: buffer)
        try Check.positive(totalVolume, .totalVolume)

        let dna = Volume(dnaMass.value(in: .grams) / dnaConcentration.value(in: .gramsPerLiter), .liters)
        let bufferVolume = totalVolume / buffer.value(in: .fold)
        let enzymeVolumes = enzymes.map {
            DigestPlan.EnzymeVolume(
                name: $0.name,
                volume: Volume($0.activity.value(in: .units) / $0.stock.value(in: .unitsPerMicroliter), .microliters))
        }
        let parts = enzymeVolumes.map(\.volume).reduce(dna + bufferVolume, +)
        let water = try Check.remainder(of: totalVolume, .totalVolume, after: parts, .components)
        let plan = DigestPlan(dna: dna, buffer: bufferVolume, enzymes: enzymeVolumes, water: water)

        return try Calculation(
            .digest, output: plan,
            inputs: [
                RecordedItem(.dnaMass, dnaMass), RecordedItem(.dnaConcentration, dnaConcentration),
                RecordedItem(.bufferConcentration, buffer), RecordedItem(.totalVolume, totalVolume),
            ] + enzymes.flatMap {
                [
                    RecordedItem(.enzymeActivity, $0.activity, name: $0.name),
                    RecordedItem(.stockConcentration, $0.stock, name: $0.name),
                ]
            },
            formula: Formula.digest,
            results: [
                RecordedItem(.dnaVolume, dna), RecordedItem(.bufferVolume, bufferVolume),
                RecordedItem(.waterVolume, water),
            ] + enzymeVolumes.map { RecordedItem(.enzymeVolume, $0.volume, name: $0.name) },
            warnings: pipetting.warnings(
                for: [(.dnaVolume, nil, dna), (.bufferVolume, nil, bufferVolume), (.waterVolume, nil, water)]
                    + enzymeVolumes.map { (.enzymeVolume, $0.name, $0.volume) }))
    }
}
