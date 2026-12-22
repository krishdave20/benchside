import Foundation

/// Melting temperature by the unified nearest-neighbor method.
///
/// Source: SantaLucia 1998, PNAS 95:1460-1465, doi 10.1073/pnas.95.4.1460. Values are from
/// Table 2, in 1 M NaCl.
enum PrimerMelting {
    static let source = "SantaLucia 1998, doi 10.1073/pnas.95.4.1460"

    /// Enthalpy in kcal/mol and entropy in cal/(K mol).
    private struct Energy {
        var enthalpy: Double
        var entropy: Double

        static func += (total: inout Energy, other: Energy) {
            total.enthalpy += other.enthalpy
            total.entropy += other.entropy
        }
    }

    /// Ten stacks cover all sixteen pairs, because a pair and its reverse complement are the
    /// same stack read from the other strand.
    private static func stack(_ pair: String) -> Energy? {
        switch pair {
        case "AA", "TT": Energy(enthalpy: -7.9, entropy: -22.2)
        case "AT": Energy(enthalpy: -7.2, entropy: -20.4)
        case "TA": Energy(enthalpy: -7.2, entropy: -21.3)
        case "CA", "TG": Energy(enthalpy: -8.5, entropy: -22.7)
        case "GT", "AC": Energy(enthalpy: -8.4, entropy: -22.4)
        case "CT", "AG": Energy(enthalpy: -7.8, entropy: -21.0)
        case "GA", "TC": Energy(enthalpy: -8.2, entropy: -22.2)
        case "CG": Energy(enthalpy: -10.6, entropy: -27.2)
        case "GC": Energy(enthalpy: -9.8, entropy: -24.4)
        case "GG", "CC": Energy(enthalpy: -8.0, entropy: -19.9)
        default: nil
        }
    }

    private static let endingInGC = Energy(enthalpy: 0.1, entropy: -2.8)
    private static let endingInAT = Energy(enthalpy: 2.3, entropy: 4.1)
    private static let symmetryEntropy = -1.4
    private static let saltCoefficient = 0.368
    /// cal/(K mol), the value the paper uses.
    private static let gasConstant = 1.987

    /// The salt correction was fitted between 0.01 and 0.3 M sodium.
    private static let fittedSodium = MolarConcentration(0.01, .molar)...MolarConcentration(0.3, .molar)

    /// `totalStrands` counts both strands of the duplex together.
    static func temperature(
        of sequence: DNASequence, totalStrands: MolarConcentration, sodium: MolarConcentration
    ) throws -> Calculation<Estimate<Temperature>> {
        try Check.positive(totalStrands, .strandConcentration)
        try Check.positive(sodium, .sodium)
        guard sequence.count >= 2 else { throw CalculationError.sequenceTooShort }

        let bases = Array(sequence.letters)
        var total = Energy(enthalpy: 0, entropy: 0)
        for (first, second) in zip(bases, bases.dropFirst()) {
            if let energy = stack(String([first, second])) { total += energy }
        }
        for end in [bases[0], bases[bases.count - 1]] {
            total += "GC".contains(end) ? endingInGC : endingInAT
        }
        let isSymmetric = sequence.isSelfComplementary
        if isSymmetric { total.entropy += symmetryEntropy }
        total.entropy += saltCoefficient * Double(bases.count - 1) * log(sodium.value(in: .molar))

        let strands = totalStrands.value(in: .molar) / (isSymmetric ? 1 : 4)
        let kelvin = 1000 * total.enthalpy / (total.entropy + gasConstant * log(strands))
        let result = Temperature(kelvin - 273.15, .celsius)

        return try Calculation(
            .meltingTemperature, output: Estimate(estimatedValue: result, basis: .nearestNeighbor),
            inputs: [
                RecordedItem(.sequence, .text(sequence.letters), source: source),
                RecordedItem(.strandConcentration, totalStrands), RecordedItem(.sodium, sodium),
            ],
            formula: isSymmetric ? Formula.selfComplementaryMelting : Formula.meltingTemperature,
            results: [RecordedItem(.meltingTemperature, result, isEstimate: true)],
            warnings: fittedSodium.contains(sodium) ? [] : [.outsideModelRange(.sodium)])
    }
}
