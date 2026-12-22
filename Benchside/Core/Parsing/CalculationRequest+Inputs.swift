extension CalculationRequest {
    /// The typed inputs, or nil while anything is missing.
    var inputs: CalculationInputs? {
        guard missing.isEmpty else { return nil }
        return switch kind {
        case .dilution: dilutionInputs
        case .workingConcentration, .molarity, .percentSolution, .agaroseGel: reagentInputs
        case .centrifuge, .cultureDensity, .growth: instrumentInputs
        default: countingInputs
        }
    }

    /// Reads a field as the type the caller expects, or nil if it holds something else.
    private func get<Q: Quantity>(_ field: Field) -> Q? {
        self[field]?.quantity as? Q
    }

    private func count(_ field: Field) -> Int? {
        guard case .count(let count)? = self[field] else { return nil }
        return count
    }

    private var dilutionInputs: CalculationInputs? {
        guard let stock = self[.stockConcentration] else { return nil }
        let pair = self[.targetConcentration].flatMap { ConcentrationPair(stock: stock, target: $0) }
        let finalVolume: Volume? = get(.finalVolume)
        guard let stockVolume: Volume = get(.stockVolume) else {
            guard let pair, let finalVolume else { return nil }
            return .dilution(pair, finalVolume: finalVolume)
        }
        if let pair { return .finalVolume(pair, stockVolume: stockVolume) }
        guard let stock = AnyConcentration(stock), let finalVolume else { return nil }
        return .finalConcentration(stock: stock, stockVolume: stockVolume, finalVolume: finalVolume)
    }

    private var reagentInputs: CalculationInputs? {
        let volume: Volume? = get(.volume)
        switch kind {
        case .workingConcentration:
            guard let reagent, let stock: MassConcentration = get(.stockConcentration),
                let finalVolume: Volume = get(.finalVolume)
            else { return nil }
            return .workingConcentration(
                reagent, stock: stock, target: get(.targetConcentration), finalVolume: finalVolume)
        case .molarity:
            guard let weighed else { return nil }
            let concentration: MolarConcentration? = get(.concentration)
            guard let mass: Mass = get(.mass) else {
                guard let concentration, let volume else { return nil }
                return .massForMolarity(weighed, concentration, volume)
            }
            if let concentration { return .volumeForMolarity(weighed, mass, concentration) }
            return volume.map { .molarityFromMass(weighed, mass, $0) }
        default:
            guard let volume else { return nil }
            if let percent: PercentVolumeVolume = get(.percent) { return .volumePercent(percent, volume) }
            guard let percent: PercentWeightVolume = get(.percent) else { return nil }
            return kind == .agaroseGel ? .agaroseGel(percent, volume) : .weightPercent(percent, volume)
        }
    }

    private var weighed: WeighedForm? {
        if let molarMass: MolarMass = get(.molarMass) {
            return WeighedForm(name: reagent?.canonical ?? "", molarMass: molarMass)
        }
        return reagent.flatMap { try? WeighedForm(term: $0, form: form) }
    }

    private var instrumentInputs: CalculationInputs? {
        switch kind {
        case .centrifuge:
            guard let radius: Length = get(.rotorRadius) else { return nil }
            if let force: CentrifugalForce = get(.force) { return .speed(force, radius: radius) }
            let speed: RotationalSpeed? = get(.speed)
            return speed.map { .force($0, radius: radius) }
        case .cultureDensity:
            guard let reading: OpticalDensity = get(.opticalDensity) else { return nil }
            guard let target: OpticalDensity = get(.targetOpticalDensity) else { return .cells(reading) }
            let volume: Volume? = get(.finalVolume)
            return volume.map { .cultureVolume(reading, target: target, finalVolume: $0) }
        default:
            guard let first: OpticalDensity = get(.firstReading),
                let second: OpticalDensity = get(.secondReading),
                let elapsed: TimeSpan = get(.elapsedTime)
            else { return nil }
            return .growth(first, second, elapsed)
        }
    }

    private var countingInputs: CalculationInputs? {
        switch kind {
        case .serialDilution:
            guard let start = self[.startConcentration].flatMap(AnyConcentration.init),
                let factor: DilutionFactor = get(.dilutionFactor), let wells = count(.wellCount),
                let volume: Volume = get(.volumePerWell)
            else { return nil }
            return .serialDilution(start: start, factor: factor, wells: wells, volumePerWell: volume)
        case .colonyCount:
            guard let colonies = count(.colonies), let factor: DilutionFactor = get(.dilutionFactor),
                let volume: Volume = get(.volumePlated)
            else { return nil }
            return .colonyCount(colonies, factor, volume)
        case .split:
            guard let suspension: Volume = get(.suspensionVolume),
                let ratio: DilutionFactor = get(.splitRatio), let volume: Volume = get(.finalVolume)
            else { return nil }
            return .split(suspension, ratio, newVessel: volume)
        case .primerResuspension:
            guard let amount: Amount = get(.amount),
                let target: MolarConcentration = get(.targetConcentration)
            else { return nil }
            return .primerResuspension(amount, target)
        default: return nil
        }
    }
}
