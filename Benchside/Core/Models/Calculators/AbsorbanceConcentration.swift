struct NucleicAcidReading: Hashable, Sendable {
    let concentration: MassConcentration
    /// Reported without a verdict. What counts as clean depends on the sample and the buffer.
    let ratio260to280: Double?
    let ratio260to230: Double?
}

enum AbsorbanceConcentration {
    /// `factor` replaces the average for the molecule type. Published values for
    /// single-stranded DNA vary.
    static func nucleicAcid(
        _ kind: NucleicAcid, a260: Absorbance, a280: Absorbance? = nil, a230: Absorbance? = nil,
        dilution: DilutionFactor = .none, pathLength: Length = Length(1, .centimeters),
        factor: MassConcentration? = nil
    ) throws -> Calculation<Estimate<NucleicAcidReading>> {
        try Check.positive(a260, .a260)
        if let a280 { try Check.positive(a280, .a280) }
        if let a230 { try Check.positive(a230, .a230) }
        try Check.atLeastOneFold(dilution, .dilutionFactor)
        try Check.positive(pathLength, .pathLength)
        let perUnit = factor ?? kind.concentrationPerA260
        try Check.positive(perUnit, .absorbanceFactor)

        let reading = NucleicAcidReading(
            concentration: perUnit
                * (a260.baseValue * dilution.baseValue / pathLength.value(in: .centimeters)),
            ratio260to280: a280.map { a260 / $0 }, ratio260to230: a230.map { a260 / $0 })
        return try Calculation(
            .absorbance, output: Estimate(estimatedValue: reading, basis: .absorbance),
            inputs: [
                RecordedItem(.moleculeType, .text(kind.rawValue)), RecordedItem(.a260, a260),
                a280.map { RecordedItem(.a280, $0) }, a230.map { RecordedItem(.a230, $0) },
                RecordedItem(.dilutionFactor, dilution), RecordedItem(.pathLength, pathLength),
                RecordedItem(
                    .absorbanceFactor, perUnit, isEstimate: true,
                    source: factor == nil ? NucleicAcid.source : nil),
            ].compactMap { $0 },
            formula: Formula.nucleicAcidAbsorbance,
            results: [
                RecordedItem(.concentration, reading.concentration, isEstimate: true),
                reading.ratio260to280.map { RecordedItem(.ratio260to280, .ratio($0)) },
                reading.ratio260to230.map { RecordedItem(.ratio260to230, .ratio($0)) },
            ].compactMap { $0 })
    }

    /// The coefficient depends on the protein, so there is no default.
    static func protein(
        a280: Absorbance, coefficient: MassExtinction, dilution: DilutionFactor = .none,
        pathLength: Length = Length(1, .centimeters)
    ) throws -> Calculation<Estimate<MassConcentration>> {
        try Check.positive(a280, .a280)
        try Check.positive(coefficient, .extinctionCoefficient)
        try Check.atLeastOneFold(dilution, .dilutionFactor)
        try Check.positive(pathLength, .pathLength)
        let result = MassConcentration(
            a280.baseValue * dilution.baseValue
                / (coefficient.baseValue * pathLength.value(in: .centimeters)),
            .milligramsPerMilliliter)
        return try Calculation(
            .absorbance, output: Estimate(estimatedValue: result, basis: .absorbance),
            inputs: [
                RecordedItem(.a280, a280), RecordedItem(.extinctionCoefficient, coefficient),
                RecordedItem(.dilutionFactor, dilution), RecordedItem(.pathLength, pathLength),
            ],
            formula: Formula.proteinAbsorbance,
            results: [RecordedItem(.concentration, result, isEstimate: true)])
    }
}
