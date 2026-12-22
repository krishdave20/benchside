struct SerialDilutionStep<C: Concentration>: Hashable, Sendable {
    let concentration: C
    /// One well per replicate.
    let wells: [Well]
}

struct SerialDilutionPlan<C: Concentration>: Hashable, Sendable {
    /// In pipetting order, strongest first.
    let steps: [SerialDilutionStep<C>]
    let plate: PlateFormat
    /// Moved from each well to the next, and thrown away from the last.
    let transferVolume: Volume
    /// Put in every diluted well before starting.
    let diluentVolume: Volume
    let volumeLeftPerWell: Volume
    let totalStock: Volume
    let totalDiluent: Volume
}

enum SerialDilution {
    /// Plans a series that runs left to right, with replicates in the rows below.
    ///
    /// `volumePerWell` is the volume after mixing and before the transfer onward. Each well
    /// ends with less, given by `volumeLeftPerWell`.
    static func plan<C: Concentration>(
        start: C, factor: DilutionFactor, wells: Int, volumePerWell: Volume, replicates: Int = 1,
        firstWellIsUndiluted: Bool = true, plate: PlateFormat = .wells96,
        pipetting: PipettingSettings = .appDefault
    ) throws -> Calculation<SerialDilutionPlan<C>> {
        try Check.positive(start, .startConcentration)
        try Check.positive(factor, .dilutionFactor)
        guard factor.baseValue > 1 else { throw CalculationError.dilutionFactorTooSmall }
        try Check.positive(wells, .wellCount)
        try Check.positive(volumePerWell, .volumePerWell)
        try Check.positive(replicates, .replicates)
        guard wells <= plate.columns, replicates <= plate.rows else {
            throw CalculationError.doesNotFitPlate
        }

        let transfer = volumePerWell / factor.baseValue
        let diluent = volumePerWell - transfer
        var concentration = firstWellIsUndiluted ? start : start / factor.baseValue
        var steps: [SerialDilutionStep<C>] = []
        for column in 0..<wells {
            let positions = (0..<replicates).map { Well(row: $0, column: column) }
            steps.append(SerialDilutionStep(concentration: concentration, wells: positions))
            concentration = concentration / factor.baseValue
        }

        let dilutedWells = firstWellIsUndiluted ? wells - 1 : wells
        let stockPerRow = firstWellIsUndiluted ? volumePerWell : transfer
        let plan = SerialDilutionPlan(
            steps: steps, plate: plate, transferVolume: transfer, diluentVolume: diluent,
            volumeLeftPerWell: diluent, totalStock: stockPerRow * Double(replicates),
            totalDiluent: diluent * Double(dilutedWells * replicates))

        return try Calculation(
            .serialDilution, output: plan,
            inputs: [
                RecordedItem(.startConcentration, start), RecordedItem(.dilutionFactor, factor),
                RecordedItem(.wellCount, .count(wells)), RecordedItem(.volumePerWell, volumePerWell),
                RecordedItem(.replicates, .count(replicates)),
                RecordedItem(.plateFormat, .count(plate.rawValue)),
            ],
            formula: Formula.serialDilution,
            results: [
                RecordedItem(.transferVolume, transfer), RecordedItem(.diluentVolume, diluent),
                RecordedItem(.volumeLeftPerWell, plan.volumeLeftPerWell),
                RecordedItem(.totalStock, plan.totalStock), RecordedItem(.totalDiluent, plan.totalDiluent),
            ] + steps.map { step in
                RecordedItem(
                    .concentration, step.concentration, name: step.wells.map(\.name).joined(separator: ", "))
            },
            warnings: pipetting.warnings(for: [
                (.transferVolume, nil, transfer), (.diluentVolume, nil, diluent),
            ]))
    }
}
