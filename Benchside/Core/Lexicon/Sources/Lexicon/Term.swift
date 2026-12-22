/// One entry in the lab vocabulary.
public struct Term: Sendable, Hashable {
    /// How the term is written, for example "ampicillin" or "µL".
    public let canonical: String
    /// Other ways people say it, or ways a recognizer may write it. Case, spaces and
    /// punctuation do not matter. Two terms may share a variant: "mikes" is µg and µL.
    public let spokenVariants: [String]
    public let category: Category
    public let toolkits: Set<Toolkit>
    /// Phrases worth giving to the recognizer, best first. Empty for words it already knows.
    public let biasPhrases: [String]
    /// Decides which phrases are dropped when there are too many.
    public let priority: Priority
    /// The forms sold in bottles, each with its own weight.
    public let chemicalForms: [ChemicalForm]
    public let definition: Definition?

    public init(
        canonical: String,
        spokenVariants: [String] = [],
        category: Category,
        toolkits: Set<Toolkit>,
        biasPhrases: [String] = [],
        priority: Priority = .normal,
        chemicalForms: [ChemicalForm] = [],
        definition: Definition? = nil
    ) {
        self.canonical = canonical
        self.spokenVariants = spokenVariants
        self.category = category
        self.toolkits = toolkits
        self.biasPhrases = biasPhrases
        self.priority = priority
        self.chemicalForms = chemicalForms
        self.definition = definition
    }

    /// The weight, but only when there is a single form. With several forms this is nil, and
    /// the caller has to ask which one is in the bottle.
    public var molecularWeight: MolecularWeight? {
        chemicalForms.count == 1 ? chemicalForms.first?.molecularWeight : nil
    }
}

public enum Category: String, Codable, Sendable, CaseIterable {
    case antibiotic, inducer, buffer, medium, reagent, enzyme, technique, organism, instrument
    case unit, verb
}

/// A group of related tools. Fields such as microbiology are lists of toolkits, so terms
/// are tagged with toolkits and never with fields.
public enum Toolkit: String, Codable, Sendable, CaseIterable {
    case core, molecular, microbialCulture, cellCulture, protein, stainingAndImaging, synthesis
}

public enum Priority: String, Codable, Sendable, CaseIterable {
    case high, normal, low

    var rank: Int {
        switch self {
        case .high: 0
        case .normal: 1
        case .low: 2
        }
    }
}

public struct MolecularWeight: Sendable, Hashable {
    public let gramsPerMole: Double

    public init(gramsPerMole: Double) {
        self.gramsPerMole = gramsPerMole
    }
}

/// One form of a reagent, such as a salt or a hydrate.
public struct ChemicalForm: Sendable, Hashable {
    public let name: String
    public let molecularWeight: MolecularWeight
    /// Where the weight came from.
    public let source: String

    public init(name: String, molecularWeight: MolecularWeight, source: String) {
        self.name = name
        self.molecularWeight = molecularWeight
        self.source = source
    }
}

public struct Definition: Codable, Sendable, Hashable {
    public let text: String
    public let source: String

    public init(text: String, source: String) {
        self.text = text
        self.source = source
    }
}
