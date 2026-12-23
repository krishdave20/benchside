import Foundation

/// Says a loud line in an indoor voice: one mark at the end instead of five, and no shouting.
enum Calm {
    /// The words that get shouted. DNA and OD are always in capitals, so this has to be a list.
    static let shouted: Set<String> = [
        "AND", "BIG", "BINGO", "BROTH", "DID", "DING", "EVER", "FAST", "FIFTY", "FINE", "FIRST", "FOR", "FULL", "GLOWING", "GREAT", "HUNGRY", "MANY", "MOST",
        "MY", "NOT", "PINK", "READ", "ROUND", "SNACK", "SO", "SOMETHING", "STILL", "SWEAR", "TELL", "THIS", "TIME", "VERY", "WAIT",
        "WHAT", "WHEEEEEEE", "WORK",
    ]

    static func down(_ text: String) -> String {
        guard text.contains(where: { "!?".contains($0) }) || text.contains(where: \.isUppercase) else { return text }
        let marks = text.replacing(/[!?]{2,}/) { $0.output.contains("?") ? "?" : "!" }
        var startsSentence = true
        return marks.replacing(/[A-Za-z']+|\.{3}|[.!?]/) { match in
            let word = String(match.output)
            defer { startsSentence = ".!?".contains(word) }
            guard shouted.contains(word) else { return word }
            return startsSentence ? word.capitalized : word.lowercased()
        }
    }
}
