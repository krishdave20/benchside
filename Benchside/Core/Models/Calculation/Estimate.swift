/// A result that is approximate by nature.
///
/// It is a separate type so that the compiler keeps the fact attached. A view that expects a
/// `CellDensity` will not accept an `Estimate<CellDensity>`. It has to ask for
/// `estimatedValue`, by name.
struct Estimate<Value: Sendable>: Sendable {
    let estimatedValue: Value
    let basis: EstimateBasis
}

/// Why the result is an estimate.
enum EstimateBasis: String, Codable, Sendable {
    /// Cells per OD depends on the strain, the medium and the instrument.
    case opticalDensity
    /// Absorbance also counts free nucleotides, the other nucleic acid and contaminants.
    case absorbance
    /// Uses an average mass per base, not the real sequence.
    case averageBaseMass
    /// Assumes a perfect match in sodium only. PCR buffers also contain magnesium.
    case nearestNeighbor
}
