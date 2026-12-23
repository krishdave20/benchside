import Lexicon

/// Notes and corrections. Both keep the words that follow exactly as they were written.
enum NoteRules {
    /// Longer openings come first, so that "note that" is not read as "note" plus "that".
    /// "Log" needs "this", "that" or "a note" after it, because of "log phase" and "log in".
    private static let openings = [
        "make a note that", "make a note of", "make a note to", "make a note", "take a note that",
        "take a note", "add a note that", "add a note", "write a note that", "write a note",
        "log a note that", "log a note", "record a note that", "record a note",
        "write down that", "write this down", "write that down", "write down",
        "jot down that", "jot this down", "jot that down", "jot down",
        "note to self that", "note to self", "note down that", "note this down", "note that down", "note down",
        "remember this", "remember that", "remember to", "remember",
        "log this", "log that", "record this", "record that", "note this", "note that", "note",
    ]

    private static let troubles = ["something went wrong", "something's gone wrong", "it went wrong", "that went wrong"]

    /// An empty note means that only the opening was said, as in "remember this". The note
    /// itself is still to come.
    static func note(_ utterance: Utterance) -> Utterance.Result? {
        // In "note, that took too long" the comma shows that "that" belongs to the note.
        let opening = openings.first { opening in
            let length = opening.split(separator: " ").count
            return utterance.starts(with: opening) && !utterance.tokens[1..<length].contains(where: \.followsBreak)
        }
        guard let opening else {
            // "Something went wrong, half of it spilled" is worth keeping whole.
            let isTrouble = troubles.contains(where: utterance.starts)
            return isTrouble ? (.note(utterance.text(from: 0)), []) : nil
        }
        let length = opening.split(separator: " ").count
        // One word on its own is too little to go on. "Note" can be a misheard "no".
        if length == 1, utterance.tokens.count == 1 { return (.unrecognized(utterance.transcript), []) }
        // "Take a note please" is still only an opening.
        if length > 1, utterance.trimmed.count <= length { return (.note(""), []) }
        let start = keepsLastWord(opening, before: utterance.tokens[length]) ? length - 1 : length
        return (.note(utterance.text(from: start)), [])
    }

    /// In "remember this gel ran hot" and "note that was the last tube", the last word of the
    /// opening is part of the note. In "remember this: the gel ran hot" it is not.
    private static func keepsLastWord(_ opening: String, before next: Token) -> Bool {
        if next.followsBreak { return false }
        if opening.hasSuffix(" this") { return !sentenceStarts.contains(next.word) }
        return opening.hasSuffix(" that") && verbs.contains(next.word)
    }

    private static let sentenceStarts: Set = [
        "the", "a", "an", "i", "i'm", "i've", "we", "we're", "we've", "my", "our", "it", "it's", "there", "there's",
    ]
    private static let verbs: Set = ["is", "isn't", "was", "wasn't", "has", "had", "will", "won't"]

    private static let corrections = [
        "make that", "make it", "i meant", "i mean", "change that to", "change it to",
        "correct that to", "that should be", "it should be", "should be", "that was", "it was",
    ]
    private static let refusals: Set = ["no", "nope", "nah", "sorry", "wait", "actually", "oops", "whoops"]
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
