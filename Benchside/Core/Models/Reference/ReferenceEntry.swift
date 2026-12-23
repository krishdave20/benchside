import Foundation

enum ReferenceError: Error, Equatable {
    case unsupportedSchema(Int)
    case missingFile
    /// Nothing without a source gets into the book.
    case missingSource(String)
    case noFacts(String)
    case badNumber(String)
    case badFormula(String)
    case unknownForm(String)
    case repeated(String)
}

/// Where a fact was read.
struct ReferenceSource: Hashable, Sendable {
    /// Such as "PubChem CID 5234".
    let name: String
    let link: URL?
    /// The day it was read, as "2026-12-23".
    let readOn: String?

    /// Throws if it is blank, so a source that says nothing cannot be made.
    init(name: String, link: URL? = nil, readOn: String? = nil) throws {
        guard let name = name.nilIfBlank else { throw ReferenceError.missingSource(name) }
        self.name = name
        self.link = link
        self.readOn = readOn
    }
}

/// One thing that is known, and who says so. The source is not optional, so a fact without one does
/// not compile.
struct ReferenceFact: Hashable, Sendable {
    enum Kind: String, CaseIterable, Sendable {
        case formula, molarMass, computedMass, atomicWeight, range, symbol, atomicNumber, value, factor, definition
    }

    enum Value: Hashable, Sendable {
        /// `spoken` is for symbols and powers that a voice would trip over.
        case text(String, spoken: String?)
        case formula(ChemicalFormula)
        case mass(MolarMass)
        case computed(FormulaMass)
        case range(Decimal, Decimal)
    }

    let kind: Kind
    let value: Value
    let source: ReferenceSource
}

/// One page of the book: a chemical, an element, a constant or a word.
struct ReferenceEntry: Identifiable, Hashable, Sendable {
    enum Kind: String, CaseIterable, Sendable { case chemical, element, constant, prefix, term, formula }

    let id: String
    let kind: Kind
    let name: String
    /// Other names it can be found by. They are not shown as facts.
    let synonyms: [String]
    /// Never empty. The first one is the main answer.
    let facts: [ReferenceFact]

    init(id: String, kind: Kind, name: String, synonyms: [String] = [], facts: [ReferenceFact]) throws {
        guard !facts.isEmpty else { throw ReferenceError.noFacts(name) }
        self.id = id
        self.kind = kind
        self.name = name
        self.synonyms = synonyms
        self.facts = facts
    }

    var formula: ChemicalFormula? {
        facts.lazy.compactMap { if case .formula(let formula) = $0.value { formula } else { nil } }.first
    }

    /// The published molar mass, or the one that was added up.
    var molarMass: MolarMass? {
        facts.lazy.compactMap { fact -> MolarMass? in
            switch fact.value {
            case .mass(let mass): mass
            case .computed(let sum): sum.molarMass
            default: nil
            }
        }.first
    }
}
