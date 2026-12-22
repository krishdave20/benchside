struct CellCount: Hashable, Sendable {
    /// In the original sample, before any dye was added.
    let liveCells: CellDensity
    let totalCells: CellDensity
    let viabilityPercent: Double
}

enum Hemocytometer {
    /// A 1 mm square under 0.1 mm of liquid.
    static let neubauerSquare = Volume(0.1, .microliters)
    static let neubauerSource = "Thermo Fisher, Gibco: Counting cells in a hemacytometer"

    /// `dilution` includes the dye. Equal parts of cells and trypan blue is 2-fold.
    static func count(
        live: Int, dead: Int, squares: Int, dilution: DilutionFactor,
        volumePerSquare: Volume = neubauerSquare
    ) throws -> Calculation<CellCount> {
        try Check.notNegative(live, .liveCells)
        try Check.notNegative(dead, .deadCells)
        let total = Double(live) + Double(dead)
        try Check.positive(total, .cellsCounted)
        try Check.positive(squares, .squaresCounted)
        try Check.atLeastOneFold(dilution, .dilutionFactor)
        try Check.positive(volumePerSquare, .volumePerSquare)

        let volumeCounted = volumePerSquare * Double(squares)
        func density(_ cells: Double) -> CellDensity {
            CellDensity(cells * dilution.baseValue / volumeCounted.value(in: .milliliters), .perMilliliter)
        }
        let result = CellCount(
            liveCells: density(Double(live)), totalCells: density(total),
            viabilityPercent: 100 * Double(live) / total)
        return try Calculation(
            .hemocytometer, output: result,
            inputs: [
                RecordedItem(.liveCells, .count(live)), RecordedItem(.deadCells, .count(dead)),
                RecordedItem(.squaresCounted, .count(squares)), RecordedItem(.dilutionFactor, dilution),
                RecordedItem(
                    .volumePerSquare, volumePerSquare,
                    source: volumePerSquare == neubauerSquare ? neubauerSource : nil),
            ],
            formula: Formula.hemocytometer,
            results: [
                RecordedItem(.liveCells, result.liveCells), RecordedItem(.totalCells, result.totalCells),
                RecordedItem(.viability, .percent(result.viabilityPercent)),
            ])
    }
}

enum ColonyCount {
    static func density(
        colonies: Int, dilution: DilutionFactor, volumePlated: Volume
    ) throws -> Calculation<ColonyDensity> {
        try Check.positive(colonies, .colonies)
        try Check.atLeastOneFold(dilution, .dilutionFactor)
        try Check.positive(volumePlated, .volumePlated)
        let result = ColonyDensity(
            Double(colonies) * dilution.baseValue / volumePlated.value(in: .milliliters), .perMilliliter)
        return try Calculation(
            .colonyCount, output: result,
            inputs: [
                RecordedItem(.colonies, .count(colonies)), RecordedItem(.dilutionFactor, dilution),
                RecordedItem(.volumePlated, volumePlated),
            ],
            formula: Formula.colonyCount, results: [RecordedItem(.colonyDensity, result)])
    }
}

enum TransformationEfficiency {
    /// `outgrowthVolume` is everything in the tube: cells, DNA and medium. `dilution` is any
    /// further dilution before plating.
    static func calculate(
        colonies: Int, dna: Mass, outgrowthVolume: Volume, dilution: DilutionFactor, volumePlated: Volume
    ) throws -> Calculation<ColoniesPerMass> {
        try Check.positive(colonies, .colonies)
        try Check.positive(dna, .dnaMass)
        try Check.positive(outgrowthVolume, .outgrowthVolume)
        try Check.atLeastOneFold(dilution, .dilutionFactor)
        try Check.positive(volumePlated, .volumePlated)
        // After a dilution there is more liquid to plate from, so compare the undiluted share.
        let undiluted = volumePlated / dilution.baseValue
        _ = try Check.remainder(of: outgrowthVolume, .outgrowthVolume, after: undiluted, .volumePlated)

        let fractionPlated = undiluted / outgrowthVolume
        let result = ColoniesPerMass(
            Double(colonies) / dna.value(in: .micrograms) / fractionPlated, .perMicrogram)
        return try Calculation(
            .transformationEfficiency, output: result,
            inputs: [
                RecordedItem(.colonies, .count(colonies)), RecordedItem(.dnaMass, dna),
                RecordedItem(.outgrowthVolume, outgrowthVolume), RecordedItem(.dilutionFactor, dilution),
                RecordedItem(.volumePlated, volumePlated),
            ],
            formula: Formula.transformation, results: [RecordedItem(.transformationEfficiency, result)])
    }
}
