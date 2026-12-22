/// A DNA sequence written 5′ to 3′, with only A, C, G and T.
struct DNASequence: Hashable, Sendable {
    let letters: String

    /// Ignores spaces and case. Anything else that is not a base is an error, so a typo never
    /// changes a melting temperature quietly.
    init(_ text: String) throws {
        let bases = text.uppercased().filter { !$0.isWhitespace }
        guard !bases.isEmpty else { throw CalculationError.emptyList(.sequence) }
        for (index, base) in bases.enumerated() where !"ACGT".contains(base) {
            throw CalculationError.invalidBase(base, position: index + 1)
        }
        letters = bases
    }

    private init(checked letters: String) {
        self.letters = letters
    }

    var count: Int { letters.count }

    var gcPercent: Double {
        100 * Double(letters.filter { "GC".contains($0) }.count) / Double(count)
    }

    var reverseComplement: DNASequence {
        let paired = letters.reversed().map { base -> Character in
            switch base {
            case "A": "T"
            case "T": "A"
            case "G": "C"
            default: "G"
            }
        }
        return DNASequence(checked: String(paired))
    }

    var isSelfComplementary: Bool { reverseComplement == self }
}

enum PrimerResuspension {
    /// Volume to add to a dried primer. The amount is printed on the tube.
    static func volume(
        amount: Amount, target: MolarConcentration, pipetting: PipettingSettings = .appDefault
    ) throws -> Calculation<Volume> {
        try Check.positive(amount, .amount)
        try Check.positive(target, .targetConcentration)
        let volume = Volume(amount.value(in: .moles) / target.value(in: .molar), .liters)
        return try Calculation(
            .primerResuspension, output: volume,
            inputs: [RecordedItem(.amount, amount), RecordedItem(.targetConcentration, target)],
            formula: Formula.volumeFromAmount, results: [RecordedItem(.volume, volume)],
            warnings: pipetting.warnings(for: .volume, volume))
    }
}
