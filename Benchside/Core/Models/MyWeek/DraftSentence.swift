import Foundation

/// A sentence that knows which parts of it came from the record.
struct DraftSentence: Hashable, Sendable {
    enum Piece: Hashable, Sendable {
        case words(String)
        /// A number with its unit, a name, somebody's own words, or a marked gap. Nothing may change it.
        case fact(String)
    }

    var pieces: [Piece]

    var text: String {
        pieces.map { piece in
            switch piece {
            case .words(let text), .fact(let text): text
            }
        }.joined()
    }
}

/// Checks a paragraph that a language model has reworded.
///
/// The model may join sentences and change small linking words, and nothing else. Every fact and every
/// other word has to be there, once each, in the same order. So it cannot change a number, drop a
/// "not", swap two names or add something nobody wrote down.
enum WordingCheck {
    /// The only words that may come and go.
    static let linking: Set = ["and", "then", "next", "also", "the", "a", "an", "was", "were", "it", "this", "which"]
    private static let marks = Set(" .,;:()")

    /// The reworded paragraph, with every fact put back exactly as it was. Nil if anything differs.
    static func accept(_ rewrite: String, for original: [DraftSentence]) -> String? {
        let rewrite = plain(rewrite).trimmed
        var wanted: [String] = []
        var found: [String] = []
        var result = ""
        var rest = rewrite[...]

        /// Takes the words before a fact, or at the end. False if they hold anything but words.
        func take(_ words: Substring) -> Bool {
            guard words.allSatisfy({ $0.isLetter || $0 == "'" || $0 == "-" || marks.contains($0) }) else { return false }
            found += content(words)
            result += words
            return true
        }

        for piece in original.flatMap(\.pieces) {
            switch piece {
            case .words(let words): wanted += content(plain(words)[...])
            case .fact(let fact):
                wanted.append(fact)
                guard let place = rest.range(of: plain(fact), options: .literal), take(rest[..<place.lowerBound]) else { return nil }
                // "5 min" must not be found inside "5 minutes".
                if let next = rest[place.upperBound...].first, next.isLetter || next.isNumber { return nil }
                if let last = rest[..<place.lowerBound].last, last.isLetter || last.isNumber { return nil }
                found.append(fact)
                result += fact
                rest = rest[place.upperBound...]
            }
        }
        guard take(rest), wanted == found, result.last == "." else { return nil }
        return result
    }

    private static func content(_ words: Substring) -> [String] {
        words.lowercased().split { marks.contains($0) }.map(String.init).filter { !linking.contains($0) }
    }

    /// Values are written with a space that does not break, which a model turns into a normal one.
    private static func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "\u{202F}", with: " ")
    }
}

/// A methods draft somebody has changed. It has the id of its session. An untouched draft is not
/// saved, because it can always be written again.
struct MethodsDraft: Identifiable, Hashable, Codable, Sendable {
    let id: Session.ID
    var text: String
}
