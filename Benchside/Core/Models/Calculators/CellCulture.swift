struct SeedingPlan: Hashable, Sendable {
    let suspensionPerWell: Volume
    let mediumPerWell: Volume
    let totalSuspension: Volume
}

enum Seeding {
    /// Volume of cell suspension per well or flask. The user gives the growth area, because it
    /// differs between makers.
    static func plan(
        target: SurfaceDensity, area: Area, suspension: CellDensity, wells: Int,
        finalVolumePerWell: Volume, pipetting: PipettingSettings = .appDefault
    ) throws -> Calculation<SeedingPlan> {
        try Check.positive(target, .seedingDensity)
        try Check.positive(area, .growthArea)
        try Check.positive(suspension, .cellDensity)
        try Check.positive(wells, .wellCount)
        try Check.positive(finalVolumePerWell, .finalVolume)
        let cells = target.value(in: .perSquareCentimeter) * area.value(in: .squareCentimeters)
        let perWell = Volume(cells / suspension.value(in: .perMilliliter), .milliliters)
        let plan = SeedingPlan(
            suspensionPerWell: perWell,
            mediumPerWell: try Check.remainder(
                of: finalVolumePerWell, .finalVolume, after: perWell, .suspensionVolume),
            totalSuspension: perWell * Double(wells))
        return try Calculation(
            .seeding, output: plan,
            inputs: [
                RecordedItem(.seedingDensity, target), RecordedItem(.growthArea, area),
                RecordedItem(.cellDensity, suspension), RecordedItem(.wellCount, .count(wells)),
                RecordedItem(.finalVolume, finalVolumePerWell),
            ],
            formula: Formula.seeding,
            results: [
                RecordedItem(.suspensionVolume, perWell), RecordedItem(.mediumVolume, plan.mediumPerWell),
                RecordedItem(.totalSuspension, plan.totalSuspension),
            ],
            warnings: pipetting.warnings(for: [
                (.suspensionVolume, nil, perWell), (.mediumVolume, nil, plan.mediumPerWell),
            ]))
    }
}

enum SplitRatio {
    /// A 1:4 split moves a quarter of the harvested cells into each new vessel. The ratio
    /// describes the cells, not the volume in the new vessel.
    static func plan(
        suspension: Volume, ratio: DilutionFactor, newVesselVolume: Volume,
        pipetting: PipettingSettings = .appDefault
    ) throws -> Calculation<DilutionVolumes> {
        try Check.positive(suspension, .suspensionVolume)
        try Check.atLeastOneFold(ratio, .splitRatio)
        try Check.positive(newVesselVolume, .finalVolume)
        let moved = suspension / ratio.baseValue
        let medium = try Check.remainder(of: newVesselVolume, .finalVolume, after: moved, .suspensionVolume)
        return try Calculation(
            .split, output: DilutionVolumes(stockVolume: moved, diluentVolume: medium),
            inputs: [
                RecordedItem(.suspensionVolume, suspension), RecordedItem(.splitRatio, ratio),
                RecordedItem(.finalVolume, newVesselVolume),
            ],
            formula: Formula.split,
            results: [RecordedItem(.suspensionVolume, moved), RecordedItem(.mediumVolume, medium)],
            warnings: pipetting.warnings(for: [
                (.suspensionVolume, nil, moved), (.mediumVolume, nil, medium),
            ]))
    }
}
