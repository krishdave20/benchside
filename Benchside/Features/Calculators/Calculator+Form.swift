import Lexicon

extension Calculator {
    /// `picked` matters for one form: the molar mass is only asked for when the reagent is not
    /// in the list.
    func lines(picked: String?) -> [FormLine] {
        func number(_ field: Field, _ units: [UnitChoice], usual: String? = nil, label: String? = nil) -> FormLine {
            FormLine(field: field, entry: .number(units), usual: usual, label: label)
        }
        func count(_ field: Field) -> FormLine { FormLine(field: field, entry: .count) }

        switch self {
        case .dilution:
            return [
                number(.stockConcentration, UnitChoice.anyConcentration),
                number(.targetConcentration, UnitChoice.anyConcentration), number(.finalVolume, UnitChoice.volumes),
            ]
        case .antibiotic:
            // One unit only. The usual value is shown in it, and 50 must never read as 50 mg/mL.
            let target = UnitChoice.of(MassConcentration.self, .microgramsPerMilliliter)
            return [
                FormLine(field: .components, entry: .choice(.antibiotic)),
                number(.stockConcentration, UnitChoice.massConcentrations),
                number(.targetConcentration, target, usual: Self.usualWorking(picked)),
                number(.finalVolume, UnitChoice.volumes),
            ]
        case .molarity:
            let mass = number(.molarMass, UnitChoice.of(MolarMass.self, .gramsPerMole))
            return [FormLine(field: .components, entry: .choice(.reagent))]
                + (picked == Self.otherReagent ? [mass] : [])
                + [number(.concentration, UnitChoice.molarConcentrations), number(.volume, UnitChoice.volumes)]
        case .percentWeight:
            return [
                number(.percent, UnitChoice.of(PercentWeightVolume.self, .percent)), number(.volume, UnitChoice.volumes),
            ]
        case .percentVolume:
            return [
                number(.percent, UnitChoice.of(PercentVolumeVolume.self, .percent)), number(.volume, UnitChoice.volumes),
            ]
        case .serialDilution:
            return [
                number(.startConcentration, UnitChoice.anyConcentration + UnitChoice.of(CellDensity.self, .perMilliliter)),
                number(.dilutionFactor, UnitChoice.fold), count(.wellCount),
                number(.volumePerWell, UnitChoice.smallVolumes),
            ]
        case .gel:
            return [
                number(.percent, UnitChoice.of(PercentWeightVolume.self, .percent)), number(.volume, UnitChoice.volumes),
            ]
        case .ligation:
            return [
                number(.vectorMass, UnitChoice.smallMasses), number(.vectorLength, UnitChoice.lengths),
                number(.insertLength, UnitChoice.lengths), FormLine(field: .molarRatio, entry: .ratio),
            ]
        case .primer:
            return [
                number(.amount, UnitChoice.of(Amount.self, .nanomoles, .picomoles, .micromoles)),
                number(.targetConcentration, UnitChoice.of(MolarConcentration.self, .micromolar, .millimolar, .nanomolar)),
            ]
        case .dnaConcentration:
            return [
                FormLine(field: .moleculeType, entry: .choice(.molecule)),
                number(.a260, UnitChoice.of(Absorbance.self, .au)),
                number(.a280, UnitChoice.of(Absorbance.self, .au), usual: ""),
                number(.a230, UnitChoice.of(Absorbance.self, .au), usual: ""),
                number(.dilutionFactor, UnitChoice.fold, usual: "1"),
                number(.pathLength, UnitChoice.of(Length.self, .centimeters), usual: "1"),
            ]
        case .protein:
            return [
                number(.a280, UnitChoice.of(Absorbance.self, .au)),
                number(.extinctionCoefficient, UnitChoice.of(MassExtinction.self, .milliliterPerMilligramCentimeter)),
                number(.dilutionFactor, UnitChoice.fold, usual: "1"),
                number(.pathLength, UnitChoice.of(Length.self, .centimeters), usual: "1"),
            ]
        case .primerTools:
            let strands = UnitChoice.of(MolarConcentration.self, .micromolar, .nanomolar)
            return [
                FormLine(field: .sequence, entry: .sequence, label: "calc.label.sequence"),
                number(.strandConcentration, strands, usual: "", label: "calc.label.strands"),
                number(.sodium, UnitChoice.of(MolarConcentration.self, .millimolar, .molar), usual: ""),
            ]
        case .digest:
            return [
                number(.dnaMass, UnitChoice.of(Mass.self, .micrograms, .nanograms)),
                number(.dnaConcentration, UnitChoice.of(MassConcentration.self, .nanogramsPerMicroliter)),
                number(.bufferConcentration, UnitChoice.of(FoldConcentration.self, .fold)),
                number(.totalVolume, UnitChoice.smallVolumes),
            ]
        case .recipe: return [number(.recipeVolume, UnitChoice.volumes), number(.finalVolume, UnitChoice.volumes)]
        case .dnaAmount:
            return [
                FormLine(field: .moleculeType, entry: .choice(.molecule)),
                number(.dnaMass, UnitChoice.smallMasses), number(.sequenceLength, UnitChoice.lengths),
            ]
        case .transformation:
            return [
                count(.colonies), number(.dnaMass, UnitChoice.smallMasses),
                number(.outgrowthVolume, UnitChoice.smallVolumes),
                number(.dilutionFactor, UnitChoice.fold, usual: "1"), number(.volumePlated, UnitChoice.smallVolumes),
            ]
        case .opticalDensity: return [number(.opticalDensity, UnitChoice.od)]
        case .targetOpticalDensity:
            return [
                number(.opticalDensity, UnitChoice.od), number(.targetOpticalDensity, UnitChoice.od),
                number(.finalVolume, UnitChoice.volumes),
            ]
        case .growth:
            return [
                number(.firstReading, UnitChoice.od), number(.secondReading, UnitChoice.od),
                number(.elapsedTime, UnitChoice.of(TimeSpan.self, .minutes, .hours)),
            ]
        case .colonies:
            return [
                count(.colonies), number(.dilutionFactor, UnitChoice.fold, usual: "1"),
                number(.volumePlated, UnitChoice.smallVolumes),
            ]
        case .cellCount:
            return [
                count(.liveCells), count(.deadCells), count(.squaresCounted),
                number(.dilutionFactor, UnitChoice.fold, usual: "1", label: "calc.label.countDilution"),
            ]
        case .split:
            return [
                number(.suspensionVolume, UnitChoice.volumes, label: "calc.label.harvested"),
                number(.splitRatio, UnitChoice.fold, label: "calc.label.splitRatio"),
                number(.finalVolume, UnitChoice.volumes, label: "calc.label.newVessel"),
            ]
        case .seeding:
            return [
                number(.seedingDensity, UnitChoice.of(SurfaceDensity.self, .perSquareCentimeter)),
                number(.growthArea, UnitChoice.of(Area.self, .squareCentimeters), label: "calc.label.areaPerWell"),
                number(.cellDensity, UnitChoice.of(CellDensity.self, .perMilliliter)), count(.wellCount),
                number(.finalVolume, UnitChoice.volumes, label: "calc.label.volumePerWell"),
            ]
        case .force:
            return [
                number(.speed, UnitChoice.of(RotationalSpeed.self, .rpm)),
                number(.rotorRadius, UnitChoice.of(Length.self, .centimeters, .millimeters)),
            ]
        case .speed:
            return [
                number(.force, UnitChoice.of(CentrifugalForce.self, .timesGravity)),
                number(.rotorRadius, UnitChoice.of(Length.self, .centimeters, .millimeters)),
            ]
        }
    }

    /// What each row of a list asks for, next to its name. Empty for a calculator without a list.
    var rowLines: [FormLine] {
        switch self {
        case .digest:
            [
                FormLine(field: .enzymeActivity, entry: .number(UnitChoice.of(EnzymeActivity.self, .units))),
                FormLine(field: .stockConcentration, entry: .number(UnitChoice.of(ActivityConcentration.self, .unitsPerMicroliter, .unitsPerMilliliter))),
            ]
        case .recipe:
            [
                FormLine(field: .amount, entry: .number(
                    UnitChoice.of(Mass.self, .grams, .milligrams, .micrograms) + UnitChoice.of(Volume.self, .milliliters, .liters, .microliters))),
            ]
        default: []
        }
    }

    /// Fields that have to hold the same kind of concentration.
    var matchedFields: [Field] { self == .dilution ? [.stockConcentration, .targetConcentration] : [] }

    /// The field that says how strong the bottle is, in the calculators that start from one.
    var stockField: Field? {
        switch self {
        case .dilution, .antibiotic: .stockConcentration
        case .serialDilution: .startConcentration
        default: nil
        }
    }

    // MARK: Menus

    static let otherReagent = "other"

    static func options(_ choice: FormChoice, in lexicon: LabLexicon) -> [String] {
        switch choice {
        case .antibiotic: AntibioticPreset.all.map(\.reagent)
        case .molecule: NucleicAcid.allCases.map(\.rawValue)
        case .reagent: weighedForms(in: lexicon).map(\.name).sorted { $0.lowercased() < $1.lowercased() } + [otherReagent]
        }
    }

    static func weighedForms(in lexicon: LabLexicon) -> [WeighedForm] {
        lexicon.terms.flatMap { term in term.chemicalForms.compactMap { try? WeighedForm(term: term, form: $0.name) } }
    }

    /// The preset in µg/mL. Without one the field has to be filled in.
    private static func usualWorking(_ reagent: String?) -> String? {
        AntibioticPreset.all.first { $0.reagent == reagent }
            .map { QuantityText().number($0.working.value(in: .microgramsPerMilliliter)) }
    }
}
