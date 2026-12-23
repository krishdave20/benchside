import Foundation

/// Recognizers settle a sentence piece by piece, with a few guesses for each piece. This puts
/// whole sentences together from them, the likeliest first.
struct GuessSentences: Equatable, Sendable {
    /// One entry per piece, each with its guesses in the recognizer's order.
    private(set) var pieces: [[String]] = []

    mutating func add(_ guesses: [String]) {
        let trimmed = guesses.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        if trimmed.contains(where: { !$0.isEmpty }) { pieces.append(trimmed) }
    }

    var likeliest: String { join(pieces.map { $0[0] }) }

    /// All first guesses, then sentences with one piece changed, then two. A third change is
    /// more likely to be a coincidence than what was said.
    func sentences(limit: Int = 120) -> [String] {
        guard !pieces.isEmpty else { return [] }
        let first = pieces.map { $0[0] }
        var found = [join(first)]
        var changed = pieces.indices.flatMap { index in
            pieces[index].dropFirst().map { guess in
                var sentence = first
                sentence[index] = guess
                return (sentence: sentence, last: index)
            }
        }
        found += changed.map { join($0.sentence) }
        changed = changed.flatMap { change in
            pieces.indices.dropFirst(change.last + 1).flatMap { index in
                pieces[index].dropFirst().map { guess in
                    var sentence = change.sentence
                    sentence[index] = guess
                    return (sentence: sentence, last: index)
                }
            }
        }
        found += changed.map { join($0.sentence) }
        return Array(found.prefix(limit))
    }

    private func join(_ words: [String]) -> String {
        words.filter { !$0.isEmpty }.joined(separator: " ")
    }
}
