/// Reads a short reply to a question that only takes a yes or a no.
///
/// It is looser than the commands, because there are only two things the reply can be. "Know" is
/// a no here, and "yeah sure, go ahead" is a yes.
enum YesOrNo {
    private static let yes: Set = ["yes", "yeah", "yep", "yup", "ya", "yah", "yas", "yess", "yea", "mhm", "mm-hmm", "uh-huh", "totally"]
    /// A yes too, unless a no comes with it, as in "not right".
    private static let softYes: Set = [
        "sure", "correct", "right", "confirm", "confirmed", "absolutely", "definitely", "ok", "okay", "fine", "good", "perfect",
        "great", "exactly", "go", "do",
    ]
    private static let no: Set = ["no", "nope", "nah", "know", "wrong", "incorrect", "neither", "nuh", "naw", "not", "don't", "dont"]
    /// Said around either one, and worth nothing alone.
    private static let fillers: Set = [
        "please", "that's", "thats", "that", "is", "it", "it's", "its", "ahead", "for", "sounds", "thanks", "thank", "you", "erlen",
        "hey", "um", "uh", "oh", "well", "of", "course", "all", "yet", "sir", "the", "just",
    ]

    /// Nil if it is neither, or both, or says anything else as well, such as "no, fifteen".
    static func read(_ text: String) -> Bool? {
        let words = Tokenizer.tokens(in: text).map(\.word)
        guard !words.isEmpty, words.count <= 6,
            words.allSatisfy({ yes.contains($0) || softYes.contains($0) || no.contains($0) || fillers.contains($0) })
        else { return nil }
        let hasNo = words.contains(where: no.contains)
        if words.contains(where: yes.contains) { return hasNo ? nil : true }
        if hasNo { return false }
        return words.contains(where: softYes.contains) ? true : nil
    }

    /// The same for several recognizers that listened to one sound, each with its guesses best
    /// first. One clear answer is enough, because "yes" is so short that the other often writes
    /// "yet". It is nil if they contradict each other, or if one of them heard a longer sentence.
    static func read(_ hearings: [[String]]) -> Bool? {
        var answers: Set<Bool> = []
        for guesses in hearings {
            guard let first = guesses.first else { continue }
            if let answer = guesses.prefix(3).lazy.compactMap(read).first(where: { _ in true }) {
                // A first guess that is a real sentence counts for more than a "yes" further down.
                guard read(first) != nil || isShort(first) else { return nil }
                answers.insert(answer)
            } else if !isShort(first) {
                return nil
            }
        }
        return answers.count == 1 ? answers.first : nil
    }

    private static func isShort(_ text: String) -> Bool {
        let tokens = Tokenizer.tokens(in: text)
        return tokens.count <= 2 && tokens.indices.allSatisfy { NumberReader.read(tokens, at: $0) == nil }
    }
}

/// A recognizer sometimes writes one sentence twice: "cancel my timer Cancel my timer".
enum Echo {
    /// Short ones stay. "Next next" may be two steps, and `CommandRules` asks about that.
    private static let fewestWords = 3

    static func removed(from text: String) -> String {
        let words = text.split(whereSeparator: \.isWhitespace)
        let plain = words.map { $0.lowercased().filter { $0.isLetter || $0.isNumber } }
        for length in stride(from: fewestWords, through: words.count / 2, by: 1) where words.count.isMultiple(of: length) {
            let first = plain.prefix(length)
            if stride(from: length, to: plain.count, by: length).allSatisfy({ plain[$0..<$0 + length] == first }) {
                return words.suffix(length).joined(separator: " ")
            }
        }
        return text
    }
}
