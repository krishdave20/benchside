/// What somebody does most at the bench. A person can pick several. It only puts things in a handier
/// order, and never hides or locks anything.
///
/// The raw values are in saved profiles. Do not rename them.
enum BenchWork: String, CaseIterable, Codable, Sendable {
    case pcr
    case cloning
    case gels
    case buffers
    case bacteria
    case cellCulture
    case proteins
}
