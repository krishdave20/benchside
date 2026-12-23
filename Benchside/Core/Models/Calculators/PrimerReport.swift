/// Everything about one primer at once: length, GC content, the other strand, and the melting
/// temperature if the reaction is known.
struct PrimerReport: Sendable {
    let length: SequenceLength
    let gcPercent: Double
    let reverseComplement: DNASequence
    /// Nil until both concentrations are given. There is no usual value to fall back on.
    let melting: Estimate<Temperature>?

    static func of(
        _ sequence: DNASequence, totalStrands: MolarConcentration? = nil, sodium: MolarConcentration? = nil
    ) throws -> Calculation<PrimerReport> {
        var melting: Calculation<Estimate<Temperature>>?
        if let totalStrands, let sodium {
            melting = try PrimerMelting.temperature(of: sequence, totalStrands: totalStrands, sodium: sodium)
        }
        let report = PrimerReport(
            length: SequenceLength(Double(sequence.count), .bases), gcPercent: sequence.gcPercent,
            reverseComplement: sequence.reverseComplement, melting: melting?.output)
        return try Calculation(
            .primerTools, output: report,
            inputs: melting?.record.inputs ?? [RecordedItem(.sequence, .text(sequence.letters))],
            formula: [melting?.record.formula, Formula.gcContent].compactMap(\.self).joined(separator: ", "),
            results: (melting?.record.results ?? []) + [
                RecordedItem(.gcContent, .percent(report.gcPercent)), RecordedItem(.sequenceLength, report.length),
                RecordedItem(.reverseComplement, .text(report.reverseComplement.letters)),
            ],
            warnings: melting?.record.warnings ?? [])
    }
}
