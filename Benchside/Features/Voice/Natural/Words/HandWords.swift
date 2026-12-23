import Foundation

/// The pronunciations in `HandWords.tsv`, written by hand for words that a dictionary lacks or
/// gets wrong. The top of that file explains its columns.
struct HandWords: Sendable {
    enum Entry: Equatable, Sendable {
        case sounds(String)
        /// Read these words in its place: "DpnI" is "D P N one".
        case words([String])
    }

    private let entries: [String: Entry]
    /// Words with a question mark in the file. Someone who says them should check them.
    let unsure: [String]

    init(text: String, accent: SpokenAccent) {
        var entries: [String: Entry] = [:]
        var unsure: [String] = []
        for line in text.split(whereSeparator: \.isNewline) where !line.hasPrefix("#") {
            let columns = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard columns.count >= 2, !columns[0].isEmpty else { continue }
            if columns[1].hasPrefix("= ") {
                entries[columns[0]] = .words(columns[1].dropFirst(2).split(separator: " ").map(String.init))
            } else if columns.count >= 3 {
                entries[columns[0]] = .sounds(columns[accent == .british ? 2 : 1])
            }
            if columns.last == "?" { unsure.append(columns[0]) }
        }
        self.entries = entries
        self.unsure = unsure
    }

    var words: [String] { entries.keys.sorted() }

    /// Small letters in the file match any capitals, capitals match only themselves.
    subscript(word: String) -> Entry? { entries[word] ?? entries[word.lowercased()] }
}
