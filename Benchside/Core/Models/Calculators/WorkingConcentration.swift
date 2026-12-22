import Lexicon

/// Usual antibiotic concentrations for selecting E. coli in LB. Starting points only: the
/// right value depends on the plasmid and the strain.
struct AntibioticPreset: Hashable, Sendable {
    /// Matches the canonical name in the lexicon.
    let reagent: String
    let working: MassConcentration
    /// Nil where no listed value was found.
    let suggestedStock: MassConcentration?
    let source: String

    private static func preset(_ reagent: String, working: Double, stock: Double?) -> AntibioticPreset {
        AntibioticPreset(
            reagent: reagent, working: MassConcentration(working, .microgramsPerMilliliter),
            suggestedStock: stock.map { MassConcentration($0, .milligramsPerMilliliter) },
            source: "Addgene, Inoculating a liquid bacterial culture")
    }

    /// Stock values are from Addgene's molecular biology reference page.
    static let all = [
        preset("ampicillin", working: 100, stock: 100),
        preset("carbenicillin", working: 100, stock: 100),
        preset("kanamycin", working: 50, stock: 50),
        preset("chloramphenicol", working: 25, stock: 25),
        preset("tetracycline", working: 10, stock: 10),
        preset("spectinomycin", working: 50, stock: 50),
        preset("gentamicin", working: 10, stock: nil),
    ]
}

enum WorkingConcentration {
    /// Volume of stock to add for a lexicon reagent. The preset is used unless `target` is given.
    /// The caller always states the stock, because it is written on the tube.
    static func stockVolume(
        for term: Term, stock: MassConcentration, target: MassConcentration? = nil,
        finalVolume: Volume, pipetting: PipettingSettings = .appDefault
    ) throws -> Calculation<DilutionVolumes> {
        let preset = AntibioticPreset.all.first { $0.reagent == term.canonical }
        guard let working = target ?? preset?.working else {
            throw CalculationError.noPreset(reagent: term.canonical)
        }
        let volumes = try Dilution.volumes(stock: stock, target: working, finalVolume: finalVolume)
        return try Calculation(
            .workingConcentration, output: volumes,
            inputs: [
                RecordedItem(.stockConcentration, stock, name: term.canonical),
                RecordedItem(
                    .targetConcentration, working, name: term.canonical,
                    source: target == nil ? preset?.source : nil),
                RecordedItem(.finalVolume, finalVolume),
            ],
            formula: Formula.dilutionStockVolume,
            results: [
                RecordedItem(.stockVolume, volumes.stockVolume, name: term.canonical),
                RecordedItem(.diluentVolume, volumes.diluentVolume),
            ],
            warnings: pipetting.warnings(for: volumes))
    }
}
