import Foundation
import Lexicon

/// The sound could have been two things. Both are read out, and the person says or taps which.
extension Conversation {
    struct Readings: Equatable {
        /// What was heard, the likelier one first. They read the way they would be acted on.
        let options: [String]
        var wasUnclear = false
    }

    /// Longer ones take too long to read out twice. A yes or no about the likelier one is quicker.
    private static let mostWords = 14

    /// False if there is nothing to choose between, so that it is asked about in another way.
    mutating func offerChoice(_ text: String, _ rival: String) -> Bool {
        let options = [text, rival]
        // Picking one has to get somewhere, not to "say that again".
        guard !isWaiting, offer == nil, options.allSatisfy({ !needsRewording($0) && $0.split(separator: " ").count <= Self.mostWords })
        else { return false }
        // A dump goes on after the sound that was in doubt.
        guard !options.contains(where: { if case .jot(.dump, _) = parser.parse($0).intent { true } else { false } }) else { return false }
        guard isWorthChoosing(text, rival) else { return false }
        let shown = options.map { parser.withDigits($0).trimmingCharacters(in: CharacterSet(charactersIn: " .?!,")) }
        guard shown[0].lowercased() != shown[1].lowercased() else { return false }
        phase = .choosing(Readings(options: shown))
        return true
    }

    /// Only if picking the wrong one would do something else: another number, or another kind of
    /// request. A timer for the "skin" instead of the "spin" is still the right timer.
    private func isWorthChoosing(_ text: String, _ rival: String) -> Bool {
        let (one, other) = (parser.parse(text), parser.parse(rival))
        guard other.confidence >= one.confidence, other.confidence > .low else { return false }
        return switch (one.intent, other.intent) {
        case (.note, .note), (.jot, .jot), (.timeLeft, .timeLeft), (.lookUp, .lookUp), (.command, .command): false
        case (.startNamedTimer(_, let first), .startNamedTimer(_, let second)): first != second
        case (.remind(let first), .remind(let second)): first.when != second.when
        default: one.intent != other.intent
        }
    }

    /// The picked one counts as heard clearly. A calculation is still read back, and whatever
    /// always needs a yes still does.
    mutating func choose(_ index: Int) {
        guard case .choosing(let readings) = phase, readings.options.indices.contains(index) else { return }
        phase = .idle
        _ = hear(readings.options[index])
    }

    /// Nil if the words fit neither, or both.
    ///
    /// A number counts only as a position. "Nineteen" and "ninety" may be the very two that were
    /// mixed up, and they would be mixed up again.
    static func choice(in transcript: String, from options: [String]) -> Int? {
        let alike = ["to": "two", "too": "two", "won": "one"]
        let tokens = Utterance(transcript).trimmed
        let fillers: Set = ["the", "number", "option", "it's", "that", "please", "i", "said", "meant", "no"]
        var words = tokens.map(\.word).filter { !fillers.contains($0) }
        if words.count == 2, words[1] == "one" { words.removeLast() }
        if words.count == 1 {
            switch alike[words[0]] ?? words[0] {
            case "first", "one", "1", "1st": return 0
            case "second", "two", "2", "2nd", "last", "other": return 1
            default: break
            }
        }
        guard !words.isEmpty, tokens.indices.allSatisfy({ NumberReader.read(tokens, at: $0) == nil }) else { return nil }
        let fits = options.indices.filter { index in
            let said = Set(Tokenizer.tokens(in: options[index]).map(\.word))
            return words.allSatisfy(said.contains)
        }
        return fits.count == 1 ? fits[0] : nil
    }
}
