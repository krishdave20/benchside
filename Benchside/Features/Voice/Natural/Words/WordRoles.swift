/// Works out what a word is doing in its sentence from the words around it. It is a handful of
/// cues that cover how Erlen talks, not a grammar.
enum WordRoles {
    private static let beforeVerbs: Set = [
        "to", "can", "will", "could", "would", "should", "must", "may", "might", "cannot", "can't", "won't", "couldn't",
        "wouldn't", "shouldn't", "do", "does", "did", "don't", "doesn't", "didn't", "let's", "please", "i", "you", "we", "they",
        "then", "not", "never", "always", "i'll", "you'll", "we'll", "it'll", "he'll",
    ]
    private static let beforeNouns: Set = [
        "a", "an", "the", "this", "that", "these", "those", "my", "your", "his", "her", "its", "our", "their", "no", "any",
        "some", "each", "every", "of", "in", "for", "with", "from", "by", "at", "on", "per", "first", "last", "next", "new",
        "old", "one", "another", "other", "which", "what", "clinical", "good",
    ]
    private static let haveForms: Set = [
        "have", "has", "had", "having", "i've", "you've", "we've", "they've", "haven't", "hasn't", "hadn't", "already",
    ]
    private static let beForms: Set = [
        "be", "is", "are", "was", "were", "been", "being", "am", "isn't", "aren't", "wasn't", "weren't", "it's", "that's", "get",
        "gets", "got",
    ]
    /// After one of these at the start of a sentence, the first word is an order: "Record the volume."
    private static let afterOrders: Set = [
        "a", "an", "the", "this", "that", "these", "those", "my", "your", "his", "her", "its", "our", "their", "it", "them",
        "every", "each", "all", "with", "at", "for", "both", "everything", "something",
    ]
    /// The dictionary takes these for verbs first. At the bench they are mostly things.
    private static let mostlyNouns: Set = ["digest", "digests", "insert", "inserts", "content", "overlap", "overlaps", "estimate"]
    private static let prepositions: Set = ["of", "in", "with", "for", "to", "at", "on", "from", "like", "after", "before", "than"]

    /// The roles that fit, the best one first. `before` and `after` are nil at a pause.
    /// `earlier` is the word before `before`.
    static func roles(of word: String, before: String?, after: String?, earlier: String? = nil) -> [WordRole] {
        // "Have you read it?"
        let isQuestion = before.map { ["you", "i", "we", "they"].contains($0.lowercased()) } == true
            && earlier.map { haveForms.contains($0.lowercased()) } == true
        let before = isQuestion ? earlier : before
        let role = role(of: word, before: before, after: after)
        return (after == nil ? [.atPause] : []) + (role.map { [$0] } ?? [])
    }

    private static func role(of word: String, before: String?, after: String?) -> WordRole? {
        let word = word.lowercased()
        let before = before?.lowercased()
        let after = after?.lowercased()
        func isBefore(_ words: Set<String>) -> Bool { before.map(words.contains) ?? false }
        func isAfter(_ words: Set<String>) -> Bool { after.map(words.contains) ?? false }

        switch word {
        case "read": return isBefore(haveForms) || isBefore(beForms) ? .participle : nil
        case "used":
            // "It is used to spin" against "you used to spin".
            return after == "to" && before != nil && !isBefore(beForms) ? .past : nil
        case "that":
            return before == nil || isBefore(prepositions) ? .pointing : nil
        case "close":
            return isAfter(["to", "enough"]) || isBefore(beForms) || isBefore(["very", "too", "so", "that's"]) ? nil : .verb
        case "use", "uses": return isBefore(beforeNouns) ? .noun : nil
        default:
            if isBefore(beforeVerbs) { return .verb }
            if before == nil, isAfter(afterOrders) || after.map(NumberWords.isNumber) == true { return .verb }
            if isBefore(beforeNouns) || mostlyNouns.contains(word) { return .noun }
            return nil
        }
    }
}
