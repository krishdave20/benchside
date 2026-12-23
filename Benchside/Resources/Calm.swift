import Foundation

/// Says a loud line in an indoor voice: one mark at the end instead of five, and no shouting.
enum Calm {
    /// The words that get shouted. DNA and OD are always in capitals, so this has to be a list.
    static let shouted: Set<String> = [
        "BIG", "BROTH", "DID", "DING", "EVER", "FAST", "FIFTY", "FIRST", "FOR", "FULL", "GLOWING", "GREAT", "HUNGRY", "KNOW", "LOT", "MANY", "AND", "BINGO", "FINE", "MOST",
        "MY", "NOT", "PINK", "READ", "SNACK", "SO", "SOMETHING", "STILL", "SWEAR", "THIS", "TIME", "VERY", "WAIT", "ROUND", "TELL",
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
