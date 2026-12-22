/// What can be wrong with a vocabulary file.
public enum LexiconError: Error, Equatable {
    case missingDataFile
    case unsupportedSchema(Int)
    case blankText(term: String)
    case duplicateCanonical(String)
    case noToolkit(term: String)
    case invalidWeight(term: String)
    case missingSource(term: String)
}

extension LabLexicon {
    static func validate(_ terms: [Term]) throws {
        var seen: Set<String> = []
        for term in terms {
            let name = term.canonical
            let texts = [name] + term.spokenVariants + term.biasPhrases
            guard texts.allSatisfy({ !normalizedKey($0).isEmpty }) else {
                throw LexiconError.blankText(term: name)
            }
            guard seen.insert(normalizedKey(name)).inserted else {
                throw LexiconError.duplicateCanonical(name)
            }
            guard !term.toolkits.isEmpty else {
                throw LexiconError.noToolkit(term: name)
            }
            for form in term.chemicalForms {
                let weight = form.molecularWeight.gramsPerMole
                guard weight.isFinite, weight > 0 else {
                    throw LexiconError.invalidWeight(term: name)
                }
            }
            let sources = term.chemicalForms.map(\.source) + [term.definition?.source].compactMap { $0 }
            guard sources.allSatisfy({ !normalizedKey($0).isEmpty }) else {
                throw LexiconError.missingSource(term: name)
            }
        }
    }
}
