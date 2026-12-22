import Lexicon

/// The typed inputs of a complete request. `run()` does the calculation.
///
/// Running can still throw a `CalculationError`, for example when the target is stronger than
/// the stock. That is a problem with the numbers, not with the parsing.
enum CalculationInputs: Hashable, Sendable {
    case dilution(ConcentrationPair, finalVolume: Volume)
    case finalConcentration(stock: AnyConcentration, stockVolume: Volume, finalVolume: Volume)
    case finalVolume(ConcentrationPair, stockVolume: Volume)
    case workingConcentration(Term, stock: MassConcentration, target: MassConcentration?, finalVolume: Volume)
    case massForMolarity(WeighedForm, MolarConcentration, Volume)
    case molarityFromMass(WeighedForm, Mass, Volume)
    case volumeForMolarity(WeighedForm, Mass, MolarConcentration)
    case weightPercent(PercentWeightVolume, Volume)
    case volumePercent(PercentVolumeVolume, Volume)
    case agaroseGel(PercentWeightVolume, Volume)
    case serialDilution(start: AnyConcentration, factor: DilutionFactor, wells: Int, volumePerWell: Volume)
    case force(RotationalSpeed, radius: Length)
    case speed(CentrifugalForce, radius: Length)
    case cells(OpticalDensity)
    case cultureVolume(OpticalDensity, target: OpticalDensity, finalVolume: Volume)
    case growth(OpticalDensity, OpticalDensity, TimeSpan)
    case colonyCount(Int, DilutionFactor, Volume)
    case split(Volume, DilutionFactor, newVessel: Volume)
    case primerResuspension(Amount, MolarConcentration)

    func run(pipetting: PipettingSettings = .appDefault) throws -> CalculationRecord {
        switch self {
        case .dilution(let pair, let volume):
            try pair.stockVolume(finalVolume: volume, pipetting: pipetting)
        case .finalConcentration(let stock, let stockVolume, let finalVolume):
            try stock.diluted(stockVolume: stockVolume, finalVolume: finalVolume, pipetting: pipetting)
        case .finalVolume(let pair, let stockVolume):
            try pair.finalVolume(stockVolume: stockVolume, pipetting: pipetting)
        case .workingConcentration(let term, let stock, let target, let volume):
            try WorkingConcentration.stockVolume(
                for: term, stock: stock, target: target, finalVolume: volume, pipetting: pipetting).record
        case .massForMolarity(let form, let concentration, let volume):
            try Molarity.mass(of: form, concentration: concentration, volume: volume).record
        case .molarityFromMass(let form, let mass, let volume):
            try Molarity.concentration(of: form, mass: mass, volume: volume).record
        case .volumeForMolarity(let form, let mass, let concentration):
            try Molarity.volume(of: form, mass: mass, concentration: concentration).record
        case .weightPercent(let percent, let volume):
            try PercentSolution.mass(for: percent, volume: volume).record
        case .volumePercent(let percent, let volume):
            try PercentSolution.liquidVolume(for: percent, volume: volume, pipetting: pipetting).record
        case .agaroseGel(let percent, let volume):
            try AgaroseGel.mass(percent: percent, volume: volume).record
        case .serialDilution(let start, let factor, let wells, let volume):
            try start.series(factor: factor, wells: wells, volumePerWell: volume, pipetting: pipetting)
        case .force(let speed, let radius): try Centrifuge.force(speed: speed, radius: radius).record
        case .speed(let force, let radius): try Centrifuge.speed(force: force, radius: radius).record
        case .cells(let reading): try CultureDensity.cells(at: reading).record
        case .cultureVolume(let culture, let target, let volume):
            try CultureDensity.volume(
                of: culture, toReach: target, in: volume, pipetting: pipetting).record
        case .growth(let first, let second, let elapsed):
            try Growth.rate(from: first, to: second, over: elapsed).record
        case .colonyCount(let colonies, let dilution, let volume):
            try ColonyCount.density(colonies: colonies, dilution: dilution, volumePlated: volume).record
        case .split(let suspension, let ratio, let volume):
            try SplitRatio.plan(
                suspension: suspension, ratio: ratio, newVesselVolume: volume, pipetting: pipetting).record
        case .primerResuspension(let amount, let target):
            try PrimerResuspension.volume(amount: amount, target: target, pipetting: pipetting).record
        }
    }
}

/// A concentration of any type. It can only be made from a value that is a concentration.
struct AnyConcentration: Hashable, Sendable {
    let value: RecordedValue

    init?(_ value: RecordedValue) {
        guard value.quantity is any Concentration else { return nil }
        self.value = value
    }

    fileprivate var concentration: (any Concentration)? { value.quantity as? any Concentration }

    // Passing an `any Concentration` to a generic function makes Swift open it, so inside the
    // function `C` is the real type, such as `MassConcentration`.

    func diluted(
        stockVolume: Volume, finalVolume: Volume, pipetting: PipettingSettings
    ) throws -> CalculationRecord {
        func run<C: Concentration>(_ stock: C) throws -> CalculationRecord {
            try Dilution.finalConcentration(
                stock: stock, stockVolume: stockVolume, finalVolume: finalVolume, pipetting: pipetting).record
        }
        guard let concentration else { throw CalculationError.notFinite(.stockConcentration) }
        return try run(concentration)
    }

    func series(
        factor: DilutionFactor, wells: Int, volumePerWell: Volume, pipetting: PipettingSettings
    ) throws -> CalculationRecord {
        func run<C: Concentration>(_ start: C) throws -> CalculationRecord {
            try SerialDilution.plan(
                start: start, factor: factor, wells: wells, volumePerWell: volumePerWell,
                pipetting: pipetting).record
        }
        guard let concentration else { throw CalculationError.notFinite(.startConcentration) }
        return try run(concentration)
    }
}

/// A stock and a target of the same type, so mg/mL is never compared with mM.
struct ConcentrationPair: Hashable, Sendable {
    let stock: AnyConcentration
    let target: AnyConcentration

    init?(stock: RecordedValue, target: RecordedValue) {
        guard let stock = AnyConcentration(stock), let target = AnyConcentration(target),
            let a = stock.concentration, let b = target.concentration, type(of: a) == type(of: b)
        else { return nil }
        self.stock = stock
        self.target = target
    }

    func stockVolume(finalVolume: Volume, pipetting: PipettingSettings) throws -> CalculationRecord {
        func run<C: Concentration>(_ stock: C) throws -> CalculationRecord {
            guard let target = target.concentration as? C else { throw CalculationError.notFinite(.targetConcentration) }
            return try Dilution.stockVolume(
                stock: stock, target: target, finalVolume: finalVolume, pipetting: pipetting).record
        }
        guard let stock = stock.concentration else { throw CalculationError.notFinite(.stockConcentration) }
        return try run(stock)
    }

    func finalVolume(stockVolume: Volume, pipetting: PipettingSettings) throws -> CalculationRecord {
        func run<C: Concentration>(_ stock: C) throws -> CalculationRecord {
            guard let target = target.concentration as? C else { throw CalculationError.notFinite(.targetConcentration) }
            return try Dilution.finalVolume(
                stock: stock, stockVolume: stockVolume, target: target, pipetting: pipetting).record
        }
        guard let stock = stock.concentration else { throw CalculationError.notFinite(.stockConcentration) }
        return try run(stock)
    }
}
