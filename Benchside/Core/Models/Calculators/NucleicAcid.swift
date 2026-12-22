/// Average values for nucleic acids of unknown sequence.
/// Source for all of them: Thermo Fisher, DNA and RNA Molecular Weights and Conversions.
/// Other published averages differ by up to about 9 percent, so results are estimates.
enum NucleicAcid: String, CaseIterable, Codable, Sendable {
    case dsDNA, ssDNA, ssRNA

    static let source = "Thermo Fisher, DNA and RNA Molecular Weights and Conversions"

    /// Concentration that gives an A260 of 1 over a 1 cm path.
    var concentrationPerA260: MassConcentration {
        switch self {
        case .dsDNA: MassConcentration(50, .microgramsPerMilliliter)
        case .ssDNA: MassConcentration(37, .microgramsPerMilliliter)
        case .ssRNA: MassConcentration(40, .microgramsPerMilliliter)
        }
    }

    /// Per base pair for dsDNA, per base otherwise. The second part covers the 5′ phosphates.
    func molarMass(length: SequenceLength) -> MolarMass {
        let bases = length.value(in: .bases)
        return switch self {
        case .dsDNA: MolarMass(bases * 607.4 + 157.9, .gramsPerMole)
        case .ssDNA: MolarMass(bases * 303.7 + 79.0, .gramsPerMole)
        case .ssRNA: MolarMass(bases * 320.5 + 159.0, .gramsPerMole)
        }
    }
}

struct NucleicAcidQuantity: Hashable, Sendable {
    let amount: Amount
    let copies: Double
}

enum NucleicAcidAmount {
    /// Molecules per mole. Exact by definition (BIPM, The International System of Units).
    private static let avogadro = 6.022_140_76e23

    static func moles(
        mass: Mass, length: SequenceLength, kind: NucleicAcid
    ) throws -> Calculation<Estimate<NucleicAcidQuantity>> {
        try Check.positive(mass, .dnaMass)
        try Check.positive(length, .sequenceLength)
        let molarMass = kind.molarMass(length: length)
        let amount = Amount(mass.value(in: .grams) / molarMass.value(in: .gramsPerMole), .moles)
        let result = NucleicAcidQuantity(amount: amount, copies: amount.value(in: .moles) * avogadro)
        return try Calculation(
            .nucleicAcidAmount, output: Estimate(estimatedValue: result, basis: .averageBaseMass),
            inputs: [
                RecordedItem(.dnaMass, mass), RecordedItem(.sequenceLength, length),
                RecordedItem(.moleculeType, .text(kind.rawValue)),
                RecordedItem(.molarMass, molarMass, isEstimate: true, source: NucleicAcid.source),
            ],
            formula: Formula.nucleicAcidAmount,
            results: [
                RecordedItem(.amount, amount, isEstimate: true),
                RecordedItem(.copies, .ratio(result.copies), isEstimate: true),
            ])
    }
}
