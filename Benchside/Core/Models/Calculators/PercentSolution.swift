enum PercentSolution {
    /// Weight per volume: 1 percent is 1 g in 100 mL of finished solution.
    static func mass(for percent: PercentWeightVolume, volume: Volume) throws -> Calculation<Mass> {
        try weigh(percent, volume, as: .percentSolution)
    }

    static func percent(mass: Mass, volume: Volume) throws -> Calculation<PercentWeightVolume> {
        try Check.positive(mass, .mass)
        try Check.positive(volume, .volume)
        let result = PercentWeightVolume(
            100 * mass.value(in: .grams) / volume.value(in: .milliliters), .percent)
        return try Calculation(
            .percentSolution, output: result,
            inputs: [RecordedItem(.mass, mass), RecordedItem(.volume, volume)],
            formula: Formula.percentFromMass, results: [RecordedItem(.percent, result)])
    }

    /// Volume per volume, starting from the pure liquid.
    static func liquidVolume(
        for percent: PercentVolumeVolume, volume: Volume, pipetting: PipettingSettings = .appDefault
    ) throws -> Calculation<DilutionVolumes> {
        try Check.positive(percent, .percent)
        try Check.positive(volume, .volume)
        guard percent.baseValue <= 100 else { throw CalculationError.overOneHundredPercent }
        let liquid = volume * (percent.baseValue / 100)
        let rest = try Check.remainder(of: volume, .volume, after: liquid, .liquidVolume)
        return try Calculation(
            .percentSolution, output: DilutionVolumes(stockVolume: liquid, diluentVolume: rest),
            inputs: [RecordedItem(.percent, percent), RecordedItem(.volume, volume)],
            formula: Formula.percentVolumeVolume,
            results: [RecordedItem(.liquidVolume, liquid), RecordedItem(.diluentVolume, rest)],
            warnings: pipetting.warnings(for: [(.liquidVolume, nil, liquid), (.diluentVolume, nil, rest)]))
    }

    fileprivate static func weigh(
        _ percent: PercentWeightVolume, _ volume: Volume, as kind: CalculationKind
    ) throws -> Calculation<Mass> {
        try Check.positive(percent, .percent)
        try Check.positive(volume, .volume)
        let mass = Mass(percent.baseValue * volume.value(in: .milliliters) / 100, .grams)
        return try Calculation(
            kind, output: mass,
            inputs: [RecordedItem(.percent, percent), RecordedItem(.volume, volume)],
            formula: Formula.percentWeightVolume, results: [RecordedItem(.mass, mass)])
    }
}

/// Gel percentages are weight per volume.
enum AgaroseGel {
    static func mass(percent: PercentWeightVolume, volume: Volume) throws -> Calculation<Mass> {
        // A thick syrup can pass 100 percent weight per volume. A gel cannot.
        guard percent.baseValue <= 100 else { throw CalculationError.overOneHundredPercent }
        return try PercentSolution.weigh(percent, volume, as: .agaroseGel)
    }
}
