/// How to make a solution from a stock and something to dilute it with.
struct DilutionVolumes: Hashable, Sendable {
    let stockVolume: Volume
    let diluentVolume: Volume
}

/// C1V1 = C2V2. `C` can be any concentration type, but stock and target must share it.
enum Dilution {
    static func stockVolume<C: Concentration>(
        stock: C, target: C, finalVolume: Volume, pipetting: PipettingSettings = .appDefault
    ) throws -> Calculation<DilutionVolumes> {
        let volumes = try volumes(stock: stock, target: target, finalVolume: finalVolume)
        return try Calculation(
            .dilution, output: volumes,
            inputs: [
                RecordedItem(.stockConcentration, stock), RecordedItem(.targetConcentration, target),
                RecordedItem(.finalVolume, finalVolume),
            ],
            formula: Formula.dilutionStockVolume,
            results: [
                RecordedItem(.stockVolume, volumes.stockVolume),
                RecordedItem(.diluentVolume, volumes.diluentVolume),
            ],
            warnings: pipetting.warnings(for: volumes))
    }

    static func finalConcentration<C: Concentration>(
        stock: C, stockVolume: Volume, finalVolume: Volume, pipetting: PipettingSettings = .appDefault
    ) throws -> Calculation<C> {
        try Check.positive(stock, .stockConcentration)
        try Check.positive(stockVolume, .stockVolume)
        try Check.positive(finalVolume, .finalVolume)
        _ = try Check.remainder(of: finalVolume, .finalVolume, after: stockVolume, .stockVolume)
        let result = stock * (stockVolume / finalVolume)
        return try Calculation(
            .dilution, output: result,
            inputs: [
                RecordedItem(.stockConcentration, stock), RecordedItem(.stockVolume, stockVolume),
                RecordedItem(.finalVolume, finalVolume),
            ],
            formula: Formula.dilutionFinalConcentration,
            results: [RecordedItem(.finalConcentration, result)],
            warnings: pipetting.warnings(for: .stockVolume, stockVolume))
    }

    static func finalVolume<C: Concentration>(
        stock: C, stockVolume: Volume, target: C, pipetting: PipettingSettings = .appDefault
    ) throws -> Calculation<Volume> {
        try Check.positive(stock, .stockConcentration)
        try Check.positive(stockVolume, .stockVolume)
        try Check.positive(target, .targetConcentration)
        try Check.target(target, isWithin: stock)
        let result = stockVolume * (stock / target)
        return try Calculation(
            .dilution, output: result,
            inputs: [
                RecordedItem(.stockConcentration, stock), RecordedItem(.stockVolume, stockVolume),
                RecordedItem(.targetConcentration, target),
            ],
            formula: Formula.dilutionFinalVolume,
            results: [RecordedItem(.finalVolume, result)],
            warnings: pipetting.warnings(for: .stockVolume, stockVolume))
    }

    /// The math on its own, for calculators that keep their own record.
    static func volumes<C: Concentration>(stock: C, target: C, finalVolume: Volume) throws -> DilutionVolumes {
        try Check.positive(stock, .stockConcentration)
        try Check.positive(target, .targetConcentration)
        try Check.positive(finalVolume, .finalVolume)
        try Check.target(target, isWithin: stock)
        let stockVolume = finalVolume * (target / stock)
        return DilutionVolumes(
            stockVolume: stockVolume,
            diluentVolume: try Check.remainder(of: finalVolume, .finalVolume, after: stockVolume, .stockVolume))
    }
}

extension PipettingSettings {
    func warnings(for volumes: DilutionVolumes) -> [CalculationWarning] {
        warnings(for: [
            (.stockVolume, nil, volumes.stockVolume), (.diluentVolume, nil, volumes.diluentVolume),
        ])
    }
}
