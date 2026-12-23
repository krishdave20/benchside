import Foundation

/// A question about the protocol that is on screen. `about` holds the words that say which part, such
/// as "wash" in "how long is the wash". It is empty for the step in front.
enum StepQuestion: Hashable, Sendable {
    case howLong(about: [String])
    case temperature(about: [String])
    case speed(about: [String])
    case howMuch(of: [String])
    /// "What do I need", for the whole protocol or for this step.
    case needs(thisStep: Bool)
    case stepWith([String])
    case stepsLeft
    /// "The 20 minute one."
    case start(TimeSpan)

    /// These only count while a protocol is on screen. Elsewhere "how long" is about a timer.
    /// `transcript` has its numbers as digits, from `IntentParser.withDigits`.
    init?(_ transcript: String) {
        let said = Utterance(transcript).trimmed.map(\.word).joined(separator: " ").replacingOccurrences(of: "’", with: "'")
        if let time = Self.time(in: said) { self = .start(time); return }
        // Numbers of the person's own make it a calculation: "how much carb for 50 mL".
        guard !said.contains(where: { $0.isNumber && $0.isASCII }) || said.hasPrefix("which step") || said.hasPrefix("what step") else { return nil }

        if said.contains(/^how many (?:more )?steps(?: are| do i have)?(?: left| to go| remain| remaining| more| are there)*$/)
            || said == "how much is left" || said == "how far along am i" {
            self = .stepsLeft
        } else if let match = said.wholeMatch(of: /how long(.*)/) {
            // Left, ago and until are about the clock, and a timer has a name of its own.
            guard !said.contains(/\b(?:left|until|till|ago|since|before|timer|have|has|did|will|protocol)\b/) else { return nil }
            self = .howLong(about: Self.words(match.1))
        } else if let match = said.wholeMatch(of: /(?:at )?(?:what's|what is|what|which)?(?: the)? ?temp(?:erature)?\b(.*)/) {
            self = .temperature(about: Self.words(match.1))
        } else if let match = said.wholeMatch(of: /how (?:hot|cold|warm)\b(.*)/) {
            self = .temperature(about: Self.words(match.1))
        } else if let match = said.wholeMatch(of: /(?:how fast|(?:at )?(?:what's|what is|what|which)(?: the)? (?:spin )?(?:speed|rpm))\b(.*)/) {
            self = .speed(about: Self.words(match.1))
        } else if let match = said.wholeMatch(of: /what(?: all)? (?:do|will) i need(?: for (.*))?/) {
            switch match.1 {
            case nil, "this", "this protocol", "the protocol", "it", "all of it": self = .needs(thisStep: false)
            case "this step", "the step", "this one": self = .needs(thisStep: true)
            default: return nil
            }
        } else if said.contains(/^(?:what are the materials|read (?:me )?the materials|what's on the materials list)$/) {
            self = .needs(thisStep: false)
        } else if let match = said.wholeMatch(of: /(?:which|what) step (?:has|have|is|uses|needs|says|mentions|with|do i|are)\b(.*)/) {
            let words = Self.words(match.1)
            guard !words.isEmpty, words != ["next"] else { return nil }
            self = .stepWith(words)
        } else if let match = said.wholeMatch(of: /how (?:much|many)\b(.*)/) {
            let words = Self.words(match.1)
            guard !words.isEmpty, !words.contains("time"), !words.contains("left") else { return nil }
            self = .howMuch(of: words)
        } else {
            return nil
        }
    }

    /// Worth asking the model which sentence is meant.
    static func isQuestion(_ transcript: String) -> Bool {
        let openers: Set = ["what", "what's", "whats", "which", "when", "where", "how", "why", "who", "do", "does", "is", "are", "should", "can"]
        return Utterance(transcript).words.first.map(openers.contains) == true
    }

    private static func time(in said: String) -> TimeSpan? {
        let pattern = /(?:(?:start|set|do|use|run|begin|make it) )?(?:the |a |an |for )?(\d+(?:\.\d+)?|one|half an)[ -]?(seconds?|secs?|minutes?|mins?|hours?|hrs?)(?: (?:one|timer|wait))?/
        guard let match = said.wholeMatch(of: pattern), let number = match.1 == "one" ? 1 : match.1 == "half an" ? 0.5 : Double(match.1)
        else { return nil }
        return TimeSpan(number, match.2.hasPrefix("s") ? .seconds : match.2.hasPrefix("m") ? .minutes : .hours)
    }

    /// The words that name something. Everything that only holds the question together is left out.
    private static func words(_ text: Substring) -> [String] {
        let small: Set = [
            "a", "an", "the", "this", "that", "it", "its", "of", "for", "to", "in", "at", "on", "is", "are", "be", "do", "does", "i", "we", "my",
            "should", "must", "need", "needs", "take", "takes", "leave", "wait", "go", "goes", "add", "put", "use", "here", "step", "one", "there",
            "have", "has", "set", "keep", "stay", "get", "right", "now", "then", "so", "again", "and", "with", "from", "into", "me", "tell", "supposed",
        ]
        return Tokenizer.tokens(in: String(text)).map(\.word).filter { !small.contains($0) }
    }
}

/// Finds the words of a question in saved text. Only the endings of words may differ.
struct WordMatch {
    let words: [String]

    func fits(_ text: String) -> Bool {
        let there = Set(Tokenizer.tokens(in: text).map { Self.stem($0.word) })
        return !words.isEmpty && words.allSatisfy { there.contains(Self.stem($0)) }
    }

    /// "Washes" and "washing" are both "wash".
    private static func stem(_ word: String) -> String {
        let word = word.lowercased()
        for ending in ["ing", "es", "ed", "s"] where word.count >= ending.count + 3 && word.hasSuffix(ending) {
            return String(word.dropLast(ending.count))
        }
        return word
    }
}
