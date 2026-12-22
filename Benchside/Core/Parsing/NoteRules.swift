import Lexicon

/// Notes and corrections. Both keep the words that follow exactly as they were written.
enum NoteRules {
    /// Longer openings come first, so that "note that" is not read as "note" plus "that".
    private static let openings = [
        "make a note that", "make a note of", "make a note to", "make a note", "take a note that",
        "take a note", "add a note that", "add a note", "write down that", "write down",
        "write that down", "record that", "note to self", "note down that", "note down", "note that", "note",
    ]

    static func note(_ utterance: Utterance) -> Utterance.Result? {
        // In "note, that took too long" the comma shows that "that" belongs to the note.
        let opening = openings.first { opening in
            let length = opening.split(separator: " ").count
            return utterance.starts(with: opening) && !utterance.tokens[1..<length].contains(where: \.followsBreak)
        }
        guard let opening else { return nil }
        let text = utterance.text(from: opening.split(separator: " ").count)
        return (text.isEmpty ? .unrecognized(utterance.transcript) : .note(text), [])
    }

    private static let corrections = [
        "make that", "make it", "i meant", "i mean", "change that to", "change it to",
        "correct that to", "that should be", "it should be", "should be", "that was", "it was",
    ]
    private static let refusals: Set = ["no", "nope", "sorry", "wait", "actually", "oops"]
    /// These are ordinary sentences unless "no" or "sorry" comes first.
    private static let onlyAfterRefusal: Set = ["i mean", "that was", "it was", "should be"]

    static func correction(_ utterance: Utterance, _ lexicon: LabLexicon) -> Utterance.Result? {
        let words = utterance.words
        var start = 0
        while start < words.count, refusals.contains(words[start]) { start += 1 }
        let rest = Array(words[start...])

        func follows(_ phrase: String) -> Bool { rest.starts(with: phrase.split(separator: " ").map(String.init)) }
        let candidates = corrections + (start > 0 ? ["i said"] : [])
        if let phrase = candidates.first(where: follows), start > 0 || !onlyAfterRefusal.contains(phrase) {
            let begin = start + phrase.split(separator: " ").count
            guard begin < words.count else { return nil }
            let hasValue = (begin..<words.count).contains { isValue(utterance.tokens, at: $0, lexicon) }
            let issues: [ParseIssue] = hasValue ? [] : [.unknownWords(Array(words[begin...]))]
            return (.correct(utterance.text(from: begin)), issues)
        }
        // "No, eighty" is a correction. "No way" is not.
        let isSentence = rest.contains { ["is", "are", "was", "were", "i", "we", "it", "they"].contains($0) }
        guard start > 0, !isSentence, refusals.subtracting(["wait", "actually"]).contains(words[0]),
            isValue(utterance.tokens, at: start, lexicon), rest.count <= 5
        else { return nil }
        return (.correct(utterance.text(from: start)), [.assumedCorrection])
    }

    private static func isValue(_ tokens: [Token], at index: Int, _ lexicon: LabLexicon) -> Bool {
        guard index < tokens.count else { return false }
        if case .ratio = tokens[index].kind { return true }
        return NumberReader.read(tokens, at: index) != nil
            || !lexicon.terms(matching: tokens[index].word).isEmpty
    }
}
