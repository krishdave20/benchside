/// One thing the language model found in a brain dump. It is only an offer until it is accepted.
struct DumpSuggestion: Hashable, Codable, Sendable {
    enum Kind: String, Hashable, Codable, Sendable, CaseIterable {
        case todo, plan, question, idea, note
    }

    let kind: Kind
    /// Tidied wording. Every number and unit in it was said.
    let text: String
    /// The person's own words that it came from, exactly as they are in the note.
    let source: String
}
