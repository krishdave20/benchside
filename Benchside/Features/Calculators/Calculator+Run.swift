import Lexicon

/// What was typed, turned into typed values.
struct FormValues {
    var values: [Field: RecordedValue] = [:]
    var choice: String?
    /// The list, for a calculator that has one.
    var rows: [Row] = []

    struct Row {
        var name: String
        var values: [Field: RecordedValue]

        func get<Q: Quantity>(_ field: Field) throws -> Q { try FormValues(values: values).get(field) }
    }

    func get<Q: Quantity>(_ field: Field) throws -> Q {
        guard let value = values[field]?.quantity as? Q else { throw CalculationError.notFinite(field) }
        return value
    }

    func get<Q: Quantity>(_ field: Field, or usual: Q) throws -> Q {
        values[field] == nil ? usual : try get(field)
    }

    func count(_ field: Field) throws -> Int {
        guard case .count(let count) = values[field] else { throw CalculationError.notFinite(field) }
        return count
    }

    func ratio(_ field: Field) throws -> Double {
        guard case .ratio(let ratio) = values[field] else { throw CalculationError.notFinite(field) }
        return ratio
    }
}

extension Calculator {
    /// Hands the values to the same calculators that voice uses. There is no math here.
    func run(_ form: FormValues, lexicon: LabLexicon) throws -> CalculationRecord {
        switch self {
        case .dilution:
            guard let stock = form.values[.stockConcentration], let target = form.values[.targetConcentration],
                let pair = ConcentrationPair(stock: stock, target: target)
            else { throw CalculationError.notFinite(.targetConcentration) }
            return try CalculationInputs.dilution(pair, finalVolume: form.get(.finalVolume)).run()
        case .antibiotic:
            guard let term = lexicon.terms.first(where: { $0.canonical == form.choice && $0.category == .antibiotic })
            else { throw CalculationError.noPreset(reagent: form.choice ?? "") }
            let target: MassConcentration? =
                form.values[.targetConcentration] == nil ? nil : try form.get(.targetConcentration)
            return try CalculationInputs.workingConcentration(
                term, stock: form.get(.stockConcentration), target: target, finalVolume: form.get(.finalVolume)).run()
        case .molarity:
            return try CalculationInputs.massForMolarity(
                weighedForm(form, lexicon), form.get(.concentration), form.get(.volume)).run()
        case .percentWeight: return try CalculationInputs.weightPercent(form.get(.percent), form.get(.volume)).run()
        case .percentVolume: return try CalculationInputs.volumePercent(form.get(.percent), form.get(.volume)).run()
        case .serialDilution:
            guard let start = form.values[.startConcentration].flatMap(AnyConcentration.init)
            else { throw CalculationError.notFinite(.startConcentration) }
            return try CalculationInputs.serialDilution(
                start: start, factor: form.get(.dilutionFactor), wells: form.count(.wellCount),
                volumePerWell: form.get(.volumePerWell)).run()
        case .gel: return try CalculationInputs.agaroseGel(form.get(.percent), form.get(.volume)).run()
        case .ligation:
            return try Ligation.insertMass(
                vectorMass: form.get(.vectorMass), vectorLength: form.get(.vectorLength),
                insertLength: form.get(.insertLength), insertsPerVector: form.ratio(.molarRatio)).record
        case .primer:
            return try CalculationInputs.primerResuspension(form.get(.amount), form.get(.targetConcentration)).run()
        case .dnaConcentration:
            let a280: Absorbance? = form.values[.a280] == nil ? nil : try form.get(.a280)
            let a230: Absorbance? = form.values[.a230] == nil ? nil : try form.get(.a230)
            return try AbsorbanceConcentration.nucleicAcid(
                molecule(form), a260: form.get(.a260), a280: a280, a230: a230, dilution: form.get(.dilutionFactor, or: .none),
                pathLength: form.get(.pathLength, or: Length(1, .centimeters))).record
        case .protein:
            return try AbsorbanceConcentration.protein(
                a280: form.get(.a280), coefficient: form.get(.extinctionCoefficient),
                dilution: form.get(.dilutionFactor, or: .none), pathLength: form.get(.pathLength, or: Length(1, .centimeters))).record
        case .primerTools:
            guard case .text(let letters) = form.values[.sequence] else { throw CalculationError.emptyList(.sequence) }
            return try PrimerReport.of(
                DNASequence(letters),
                totalStrands: form.values[.strandConcentration] == nil ? nil : form.get(.strandConcentration),
                sodium: form.values[.sodium] == nil ? nil : form.get(.sodium)).record
        case .digest:
            return try RestrictionDigest.plan(
                dnaMass: form.get(.dnaMass), dnaConcentration: form.get(.dnaConcentration),
                enzymes: form.rows.map {
                    EnzymeAddition(name: $0.name, activity: try $0.get(.enzymeActivity), stock: try $0.get(.stockConcentration))
                },
                buffer: form.get(.bufferConcentration), totalVolume: form.get(.totalVolume)).record
        case .recipe:
            return try RecipeScaler.scale(
                form.rows.map { RecipeItem(name: $0.name, amount: try ingredient($0)) },
                from: form.get(.recipeVolume), to: form.get(.finalVolume)).record
        case .dnaAmount:
            return try NucleicAcidAmount.moles(
                mass: form.get(.dnaMass), length: form.get(.sequenceLength), kind: molecule(form)).record
        case .transformation:
            return try TransformationEfficiency.calculate(
                colonies: form.count(.colonies), dna: form.get(.dnaMass), outgrowthVolume: form.get(.outgrowthVolume),
                dilution: form.get(.dilutionFactor, or: .none), volumePlated: form.get(.volumePlated)).record
        case .opticalDensity: return try CalculationInputs.cells(form.get(.opticalDensity)).run()
        case .targetOpticalDensity:
            return try CalculationInputs.cultureVolume(
                form.get(.opticalDensity), target: form.get(.targetOpticalDensity),
                finalVolume: form.get(.finalVolume)).run()
        case .growth:
            return try CalculationInputs.growth(
                form.get(.firstReading), form.get(.secondReading), form.get(.elapsedTime)).run()
        case .colonies:
            return try CalculationInputs.colonyCount(
                form.count(.colonies), form.get(.dilutionFactor, or: .none), form.get(.volumePlated)).run()
        case .cellCount:
            return try Hemocytometer.count(
                live: form.count(.liveCells), dead: form.count(.deadCells), squares: form.count(.squaresCounted),
                dilution: form.get(.dilutionFactor, or: .none)).record
        case .split:
            return try CalculationInputs.split(
                form.get(.suspensionVolume), form.get(.splitRatio), newVessel: form.get(.finalVolume)).run()
        case .seeding:
            return try Seeding.plan(
                target: form.get(.seedingDensity), area: form.get(.growthArea), suspension: form.get(.cellDensity),
                wells: form.count(.wellCount), finalVolumePerWell: form.get(.finalVolume)).record
        case .force: return try CalculationInputs.force(form.get(.speed), radius: form.get(.rotorRadius)).run()
        case .speed: return try CalculationInputs.speed(form.get(.force), radius: form.get(.rotorRadius)).run()
        }
    }

    private func ingredient(_ row: FormValues.Row) throws -> RecipeItem.Amount {
        if case .volume(let volume) = row.values[.amount] { return .volume(volume) }
        return .mass(try row.get(.amount))
    }

    private func molecule(_ form: FormValues) throws -> NucleicAcid {
        guard let kind = form.choice.flatMap(NucleicAcid.init) else { throw CalculationError.notFinite(.moleculeType) }
        return kind
    }

    private func weighedForm(_ form: FormValues, _ lexicon: LabLexicon) throws -> WeighedForm {
        if form.choice == Self.otherReagent { return WeighedForm(name: "", molarMass: try form.get(.molarMass)) }
        guard let match = Self.weighedForms(in: lexicon).first(where: { $0.name == form.choice })
        else { throw CalculationError.noMolecularWeight(reagent: form.choice ?? "") }
        return match
    }
}
