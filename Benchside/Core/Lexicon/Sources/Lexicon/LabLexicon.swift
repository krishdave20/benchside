import Foundation

/// The lab vocabulary, with lookup by spoken form.
///
/// The name differs from the module name on purpose. If both were `Lexicon`, writing
/// `Lexicon.Term` in another module would look for `Term` inside this type and fail.
public struct LabLexicon: Sendable {
    /// Version of the vocabulary data.
    public let version: String
    public let terms: [Term]
    /// Everyday words and short phrases from the bench, such as "heat shock". They have no meaning
    /// for a calculation. A recognizer that is told about them mishears them less.
    public let benchPhrases: [String]
    /// Every single word in the vocabulary, normalized.
    private let words: Set<String>

    /// Normalized spoken form to positions in `terms`.
    private let index: [String: [Int]]

    /// The file layout this code reads. Raise it when the layout changes, not when terms do.
    static let supportedSchema = 1

    public init(version: String, terms: [Term], benchPhrases: [String] = []) throws {
        try Self.validate(terms)

        var index: [String: [Int]] = [:]
        for (position, term) in terms.enumerated() {
            let keys = Set(([term.canonical] + term.spokenVariants).map(normalizedKey))
            for key in keys where !key.isEmpty {
                index[key, default: []].append(position)
            }
        }
        self.version = version
        self.terms = terms
        self.benchPhrases = benchPhrases
        self.index = index
        words = Set((terms.flatMap { [$0.canonical] + $0.spokenVariants } + benchPhrases)
            .flatMap { $0.split(separator: " ") }.map { normalizedKey(String($0)) })
    }

    public init(data: Data) throws {
        // The version is read on its own first, so that a newer file gives a clear error.
        let schema = try JSONDecoder().decode(SchemaHeader.self, from: data).schemaVersion
        guard schema == Self.supportedSchema else {
            throw LexiconError.unsupportedSchema(schema)
        }
        let file = try JSONDecoder().decode(LexiconFile.self, from: data)
        try self.init(version: file.version, terms: file.terms, benchPhrases: file.benchPhrases ?? [])
    }

    /// Loads the vocabulary that ships with the package. Load it once and keep it.
    public static func bundled() throws -> LabLexicon {
        guard let url = Bundle.module.url(forResource: "terms", withExtension: "json") else {
            throw LexiconError.missingDataFile
        }
        return try LabLexicon(data: Data(contentsOf: url))
    }

    /// Every term that `spoken` can mean, in file order. More than one result means the word
    /// is ambiguous and the caller needs context to choose.
    public func terms(matching spoken: String) -> [Term] {
        (index[normalizedKey(spoken)] ?? []).map { terms[$0] }
    }

    /// True if the word is part of any name or phrase in the vocabulary.
    public func knows(word: String) -> Bool { words.contains(normalizedKey(word)) }

    /// True when both are the same word, or two ways to say one term: "Kan" and "kanamycin".
    /// Works for words that are not in the vocabulary too.
    public func isSameName(_ a: String, _ b: String) -> Bool {
        let (a, b) = (normalizedKey(a), normalizedKey(b))
        guard !a.isEmpty, !b.isEmpty else { return false }
        return a == b || !Set(index[a] ?? []).isDisjoint(with: index[b] ?? [])
    }
}

private struct SchemaHeader: Decodable {
    let schemaVersion: Int
}

private struct LexiconFile: Decodable {
    let version: String
    let terms: [Term]
    let benchPhrases: [String]?
}
