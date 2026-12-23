/// A field of research. A person can pick several, and the choice never hides or locks anything.
///
/// The raw values are in saved profiles and in the bundled protocol files. Do not rename them.
enum LabField: String, CaseIterable, Codable, Sendable {
    case microbiology
    case cellCulture
    case molecularBiology
    case proteinBiochemistry
    case chemistry
    case microscopyHistology
    case plantBiology
    case teachingLab
}

/// How new somebody is to research, in their own view. Raw values are saved, so do not rename them.
enum ResearchExperience: String, CaseIterable, Codable, Sendable {
    case justStarted
    case someExperience
    case experienced
}
