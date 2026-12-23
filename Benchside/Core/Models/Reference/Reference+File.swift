import Foundation
import Lexicon

// Reading the book from its file. Anything without a source, with a number that is not one, or with
// a formula that does not match its record is refused here, so it can never reach a screen.
extension Reference {
    static let fileName = "reference"
    /// The file layout this code reads. Raise it when the layout changes, not when facts do.
    static let supportedSchema = 1

    /// Reads the file in the app. Make it once and keep it.
    static func bundled(lexicon: LabLexicon, in bundle: Bundle = .main) throws -> Reference {
        guard let url = bundle.url(forResource: fileName, withExtension: "json") else { throw ReferenceError.missingFile }
        return try Reference(file: Data(contentsOf: url), lexicon: lexicon)
    }

    init(file data: Data, lexicon: LabLexicon) throws {
        let schema = try JSONDecoder().decode(ReferenceFile.Header.self, from: data).schemaVersion
        guard schema == Self.supportedSchema else { throw ReferenceError.unsupportedSchema(schema) }
        let file = try JSONDecoder().decode(ReferenceFile.self, from: data)
        let sources = try SourceList(file.sources)
        let weights = try AtomicWeightTable(
            source: sources[file.atomicWeights.source], intervalSource: sources[file.atomicWeights.intervalSource],
            elements: file.atomicWeights.elements.map { try $0.element() })

        var links: [LexiconLink: ReferenceFile.Chemical] = [:]
        var entries: [ReferenceEntry] = []
        for chemical in file.chemicals {
            guard let link = chemical.lexicon else {
                entries.append(try chemical.entry(weights: weights, sources: sources))
                continue
            }
            guard links.updateValue(chemical, forKey: link) == nil else { throw ReferenceError.repeated(link.form) }
        }
        entries += try Self.entries(from: lexicon, links: &links, weights: weights, sources: sources)
        // A formula for something the lexicon does not have is a mistake in the file.
        if let left = links.keys.first { throw ReferenceError.unknownForm("\(left.term), \(left.form)") }
        entries += try weights.elements.map { try $0.entry(in: weights) }
        entries += try file.facts.map { try $0.entry(sources: sources) }
        try self.init(version: file.version, weights: weights, entries: entries)
    }

    /// Chemicals and definitions the lexicon already has, each with the source it gives. The file adds
    /// their formulas. Weights stay in the lexicon, so there is one copy of each.
    private static func entries(
        from lexicon: LabLexicon, links: inout [LexiconLink: ReferenceFile.Chemical], weights: AtomicWeightTable,
        sources: SourceList
    ) throws -> [ReferenceEntry] {
        var entries: [ReferenceEntry] = []
        for term in lexicon.terms {
            for form in term.chemicalForms {
                var facts: [ReferenceFact] = []
                let chemical = links.removeValue(forKey: LexiconLink(term: term.canonical, form: form.name))
                if let chemical { facts.append(try chemical.formulaFact(weights: weights, sources: sources)) }
                facts.append(ReferenceFact(
                    kind: .molarMass, value: .mass(MolarMass(form.molecularWeight.gramsPerMole, .gramsPerMole)),
                    source: try ReferenceSource(name: form.source)))
                let name = if term.chemicalForms.count == 1 { term.canonical }
                    else if form.name.lowercased().contains(term.canonical.lowercased()) { form.name }
                    else { "\(term.canonical), \(form.name)" }
                entries.append(try ReferenceEntry(
                    id: "chemical/\(term.canonical)/\(form.name)", kind: .chemical, name: name,
                    synonyms: [term.canonical] + term.spokenVariants + (chemical?.synonyms ?? []), facts: facts))
            }
            if let definition = term.definition {
                entries.append(try ReferenceEntry(
                    id: "term/\(term.canonical)", kind: .term, name: term.canonical, synonyms: term.spokenVariants,
                    facts: [ReferenceFact(
                        kind: .definition, value: .text(definition.text, spoken: nil),
                        source: try ReferenceSource(name: definition.source))]))
            }
        }
        return entries
    }
}

struct LexiconLink: Hashable, Decodable {
    let term: String
    let form: String
}

private struct SourceList {
    private let all: [String: ReferenceSource]

    init(_ list: [ReferenceFile.Source]) throws {
        all = try Dictionary(uniqueKeysWithValues: list.map { source in
            guard source.license.nilIfBlank != nil, let link = URL(string: source.link) else {
                throw ReferenceError.missingSource(source.id)
            }
            return (source.id, try ReferenceSource(name: source.name, link: link, readOn: source.readOn))
        })
    }

    subscript(id: String) -> ReferenceSource {
        get throws {
            guard let source = all[id] else { throw ReferenceError.missingSource(id) }
            return source
        }
    }
}

private struct ReferenceFile: Decodable {
    struct Header: Decodable { let schemaVersion: Int }

    struct Source: Decodable {
        let id, name, link, license, readOn: String
    }

    struct Weights: Decodable {
        let source, intervalSource: String
        let elements: [Element]
    }

    struct Element: Decodable {
        let number: Int
        let symbol, name: String
        let spellings: [String]?
        let weight, uncertainty: String?
        let interval: [String]?

        func element() throws -> ChemicalElement {
            var found: AtomicWeight?
            if let weight {
                var range: ClosedRange<Decimal>?
                if let interval {
                    guard interval.count == 2 else { throw ReferenceError.badNumber(name) }
                    let (low, high) = (try number(interval[0]), try number(interval[1]))
                    guard low < high else { throw ReferenceError.badNumber(name) }
                    range = low...high
                }
                found = AtomicWeight(
                    printed: weight, value: try number(weight), uncertainty: try number(uncertainty ?? ""), interval: range)
            }
            return ChemicalElement(number: number, symbol: symbol, name: name, spellings: spellings ?? [], weight: found)
        }

        private func number(_ text: String) throws -> Decimal {
            guard text.wholeMatch(of: /\d+(\.\d+)?/) != nil,
                let number = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")), number > 0 else {
                throw ReferenceError.badNumber("\(name): \(text)")
            }
            return number
        }
    }

    struct Chemical: Decodable {
        /// Set for a chemical that is in the lexicon, which then gives the name and the weight.
        let lexicon: LexiconLink?
        let name: String?
        let synonyms: [String]?
        /// The way people write it.
        let formula: String
        /// The way the source prints it. Both have to have the same atoms.
        let printed: String
        let gramsPerMole: Double?
        let source, record: String

        func formulaFact(weights: AtomicWeightTable, sources: SourceList) throws -> ReferenceFact {
            let read = try weights.formula(formula)
            guard try weights.formula(printed).atoms == read.atoms else { throw ReferenceError.badFormula(formula) }
            return ReferenceFact(kind: .formula, value: .formula(read), source: try namedSource(sources))
        }

        func entry(weights: AtomicWeightTable, sources: SourceList) throws -> ReferenceEntry {
            guard let name = name?.nilIfBlank else { throw ReferenceError.badFormula(formula) }
            guard let gramsPerMole, gramsPerMole > 0 else { throw ReferenceError.badNumber(name) }
            let mass = ReferenceFact(
                kind: .molarMass, value: .mass(MolarMass(gramsPerMole, .gramsPerMole)), source: try namedSource(sources))
            return try ReferenceEntry(
                id: "chemical/\(name)", kind: .chemical, name: name, synonyms: synonyms ?? [],
                facts: [try formulaFact(weights: weights, sources: sources), mass])
        }

        /// "PubChem CID 962", the same way the lexicon writes it.
        private func namedSource(_ sources: SourceList) throws -> ReferenceSource {
            guard let record = record.nilIfBlank else { throw ReferenceError.missingSource(formula) }
            let source = try sources[source]
            return try ReferenceSource(name: "\(source.name) \(record)", link: source.link, readOn: source.readOn)
        }
    }

    struct Fact: Decodable {
        enum Kind: String, Decodable { case constant, prefix, term }
        let kind: Kind
        let name: String
        let synonyms: [String]?
        let symbol, value: String
        let spoken, source: String
        /// Only for a symbol that a voice cannot read.
        let spokenSymbol: String?

        func entry(sources: SourceList) throws -> ReferenceEntry {
            guard value.nilIfBlank != nil, spoken.nilIfBlank != nil else { throw ReferenceError.noFacts(name) }
            let source = try sources[source]
            let main: (entry: ReferenceEntry.Kind, fact: ReferenceFact.Kind) = switch kind {
            case .constant: (.constant, .value)
            case .prefix: (.prefix, .factor)
            case .term: (.term, .definition)
            }
            return try ReferenceEntry(
                id: "\(kind.rawValue)/\(name)", kind: main.entry, name: name, synonyms: synonyms ?? [],
                facts: [
                    ReferenceFact(kind: main.fact, value: .text(value, spoken: spoken), source: source),
                    ReferenceFact(kind: .symbol, value: .text(symbol, spoken: spokenSymbol), source: source),
                ])
        }
    }

    let version: String
    let sources: [Source]
    let atomicWeights: Weights
    let chemicals: [Chemical]
    let facts: [Fact]
}

private extension ChemicalElement {
    func entry(in table: AtomicWeightTable) throws -> ReferenceEntry {
        var facts: [ReferenceFact] = []
        if let weight {
            facts.append(ReferenceFact(kind: .atomicWeight, value: .text(weight.printed, spoken: nil), source: table.source))
        }
        facts.append(ReferenceFact(kind: .symbol, value: .text(symbol, spoken: nil), source: table.source))
        facts.append(ReferenceFact(kind: .atomicNumber, value: .text(String(number), spoken: nil), source: table.source))
        if let interval = weight?.interval {
            facts.append(ReferenceFact(
                kind: .range, value: .range(interval.lowerBound, interval.upperBound), source: table.intervalSource))
        }
        return try ReferenceEntry(id: "element/\(symbol)", kind: .element, name: name, synonyms: spellings, facts: facts)
    }
}
