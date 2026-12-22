import Foundation

/// Cells per mL at an OD600 of 1. It varies with strain, medium and spectrophotometer, so
/// the user can replace it with their own plate counts.
struct ODCalibration: Hashable, Sendable {
    let cellsAtODOne: CellDensity
    let source: String

    static let eColiMG1655InLB = ODCalibration(
        cellsAtODOne: CellDensity(7e8, .perMilliliter),
        source: "BioNumbers BNID 104831, from Sezonov 2007, doi 10.1128/JB.01368-07")
}

enum CultureDensity {
    static func cells(
        at reading: OpticalDensity, calibration: ODCalibration = .eColiMG1655InLB
    ) throws -> Calculation<Estimate<CellDensity>> {
        try Check.positive(reading, .opticalDensity)
        try Check.positive(calibration.cellsAtODOne, .cellsPerOD)
        let cells = calibration.cellsAtODOne * reading.value(in: .od600)
        return try Calculation(
            .cultureDensity, output: Estimate(estimatedValue: cells, basis: .opticalDensity),
            inputs: [
                RecordedItem(.opticalDensity, reading),
                RecordedItem(.cellsPerOD, calibration.cellsAtODOne, isEstimate: true, source: calibration.source),
            ],
            formula: Formula.cellsFromOD, results: [RecordedItem(.cellDensity, cells, isEstimate: true)])
    }

    /// Volume of culture to dilute to a target OD.
    static func volume(
        of culture: OpticalDensity, toReach target: OpticalDensity, in finalVolume: Volume,
        pipetting: PipettingSettings = .appDefault
    ) throws -> Calculation<Estimate<DilutionVolumes>> {
        try Check.positive(culture, .opticalDensity)
        try Check.positive(target, .targetOpticalDensity)
        let volumes = try Dilution.volumes(stock: culture, target: target, finalVolume: finalVolume)
        return try Calculation(
            .cultureDensity, output: Estimate(estimatedValue: volumes, basis: .opticalDensity),
            inputs: [
                RecordedItem(.opticalDensity, culture), RecordedItem(.targetOpticalDensity, target),
                RecordedItem(.finalVolume, finalVolume),
            ],
            formula: Formula.dilutionStockVolume,
            results: [
                RecordedItem(.stockVolume, volumes.stockVolume, isEstimate: true),
                RecordedItem(.diluentVolume, volumes.diluentVolume, isEstimate: true),
            ],
            warnings: pipetting.warnings(for: volumes))
    }
}

struct GrowthResult: Hashable, Sendable {
    let doublingTime: TimeSpan
    let growthRate: GrowthRate
}

enum Growth {
    /// Assumes exponential growth between the two readings.
    static func rate(
        from first: OpticalDensity, to second: OpticalDensity, over elapsed: TimeSpan
    ) throws -> Calculation<Estimate<GrowthResult>> {
        try Check.positive(first, .firstReading)
        try Check.positive(second, .secondReading)
        try Check.positive(elapsed, .elapsedTime)
        guard second > first else { throw CalculationError.noGrowth }
        let logRatio = log(second / first)
        let result = GrowthResult(
            doublingTime: elapsed * (log(2) / logRatio),
            growthRate: GrowthRate(logRatio / elapsed.value(in: .hours), .perHour))
        return try Calculation(
            .growth, output: Estimate(estimatedValue: result, basis: .opticalDensity),
            inputs: [
                RecordedItem(.firstReading, first), RecordedItem(.secondReading, second),
                RecordedItem(.elapsedTime, elapsed),
            ],
            formula: Formula.doublingTime,
            results: [
                RecordedItem(.doublingTime, result.doublingTime, isEstimate: true),
                RecordedItem(.growthRate, result.growthRate, isEstimate: true),
            ])
    }
}
