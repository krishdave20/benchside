/// A transcript cut into tokens, with filler words removed from both ends.
struct Utterance: Sendable {
    typealias Result = (intent: Intent, issues: [ParseIssue])

    let transcript: String
    let tokens: [Token]

    private static let openers: Set = ["um", "umm", "uh", "er", "erm", "ok", "okay", "so", "hey", "please", "benchside"]
    private static let closers: Set = ["please", "thanks", "now", "um", "uh"]
    private static let requests = [["can", "you"], ["could", "you"], ["would", "you"], ["will", "you"], ["thank", "you"]]

    init(_ transcript: String) {
        self.transcript = transcript
        var tokens = Tokenizer.tokens(in: transcript)[...]
        while let first = tokens.first {
            if Self.openers.contains(first.word) {
                tokens = tokens.dropFirst()
            } else if Self.requests.contains(tokens.prefix(2).map(\.word)) {
                tokens = tokens.dropFirst(2)
            } else {
                break
            }
        }
        self.tokens = Array(tokens)
    }

    var words: [String] { tokens.map(\.word) }

    /// Without "please" at the end. Notes and corrections keep every word.
    var trimmed: [Token] {
        var tokens = tokens
        while let last = tokens.last, Self.closers.contains(last.word) {
            // "100 uM" ends in a unit, not in "um".
            if last.word == "um", last.text != "um" || tokens.dropLast().last?.isNumber ?? false { break }
            tokens.removeLast()
        }
        return tokens
    }

    func starts(with phrase: String) -> Bool {
        words.starts(with: phrase.split(separator: " ").map(String.init))
    }

    /// The original text from a token to the end, with its case and punctuation.
    func text(from index: Int) -> String {
        guard index < tokens.count else { return "" }
        var text = transcript[tokens[index].range.lowerBound...]
        while let last = text.last, last.isWhitespace { text = text.dropLast() }
        return String(text)
    }

    /// Lower case words with articles and the given words left out. Nil if nothing is left.
    static func name(_ tokens: some Sequence<Token>, dropping extra: Set<String> = []) -> String? {
        let dropped = extra.union(["the", "a", "an", "my", "our", "this", "that"])
        let words = tokens.map(\.word).filter { !dropped.contains($0) }
        return words.isEmpty ? nil : words.joined(separator: " ")
    }
}
