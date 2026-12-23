import Foundation

/// Goes through an answer from the language model before anyone hears it.
///
/// The model talks well and knows little, so a sentence is dropped if it has a number nobody gave it,
/// if it says how to go on with an experiment, or if it says that something was done. What came after
/// it goes too, because it may be about the part that is gone.
struct TalkCheck {
    /// Turns "twelve" into "12", so both ways to write a number count.
    let withDigits: (String) -> String

    /// Nil if nothing is left. `known` is everything the model was told or that was said before.
    func passed(_ answer: String, known: [String]) -> String? {
        let numbers = Set(known.flatMap(numbers))
        let told = known.joined(separator: " ").lowercased()
        let measured = Set(known.flatMap(measures))
        var kept: [String] = []
        answer.enumerateSubstrings(in: answer.startIndex..., options: .bySentences) { sentence, _, _, stop in
            guard let sentence = sentence?.trimmingCharacters(in: .whitespacesAndNewlines), !sentence.isEmpty else { return }
            guard self.numbers(in: sentence).allSatisfy(numbers.contains), measures(in: sentence).allSatisfy(measured.contains), !claims(sentence), !directs(sentence, told: told)
            else { return stop = true }
            kept.append(sentence)
        }
        let text = kept.joined(separator: " ")
        return text.isEmpty || Self.isNone(text) ? nil : text
    }

    /// The words were meant for somebody else.
    static func isNone(_ answer: String) -> Bool { answer.lowercased().filter(\.isLetter) == "none" }

    func numbers(in text: String) -> [String] {
        // "Two ends of DNA" and "three of them" count things, and measure nothing.
        let counted = text.replacing(#/\b(?:two|three|four)\s+(?!(?:and|point|hundred|thousand|times|fold|x|to)\b)(\w+)/#.ignoresCase()) { match in
            Self.isUnit(String(match.output.1)) ? String(match.output.0) : String(match.output.1)
        }
        let digits = withDigits(counted)
        var found = digits.matches(of: #/\d+(?:[.,]\d+)*/#).map { String($0.output) }
        // "One" alone is rarely a number, but "one minute" is.
        if digits.lowercased().contains(#/\b(?:one|a|an|half an?)\s+(?:second|minute|hour|day|gram|liter|litre|mil|milliliter|microliter|milligram|microgram|percent|degree)s?\b/#) {
            found.append("1")
        }
        return found
    }

    /// "Seventeen" does not make "seventeen minutes left" true, so a number counts with its unit.
    private func measures(in text: String) -> [String] {
        withDigits(text).lowercased().matches(of: #/(\d+(?:[.,]\d+)*)[ -]*([a-z\u{b5}\u{3bc}%]+)/#).compactMap { match in
            let word = String(match.output.2)
            guard Self.isUnit(word) || word == "s" || word == "h" else { return nil }
            let short = ["ml": "mil", "s": "sec", "h": "hou", "hr": "hou", "hrs": "hou"][word] ?? String(word.prefix(3))
            return "\(match.output.1)\(short)"
        }
    }

    private static func isUnit(_ word: String) -> Bool {
        let units = ["sec", "min", "hour", "day", "week", "gram", "lit", "mil", "micro", "nano", "pico", "mol", "percent", "degree", "volt", "amp", "unit", "rpm", "g", "ml", "kb", "kilo", "cycle", "part"]
        let word = word.lowercased()
        return word.contains(where: \.isNumber) || units.contains { word == $0 || $0.count > 2 && word.hasPrefix($0) }
    }

    /// "I've started it" is never true in a chat.
    private func claims(_ sentence: String) -> Bool {
        let words = sentence.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        if words.contains(#/\bon the clock\b|^\W*(?:all )?(?:done|saved|noted|added|same note)\b|\b(?:got|have) (?:it|that) (?:down|saved|noted)\b|\b(?:is|it's|they're|are) on (?:the|your) list\b/#) { return true }
        // Nobody told it which tube is which, or that something is safe. And it takes their side.
        if words.contains(#/\b(?:is|was) the one with\b|\bsafe\b|\btrust the process\b|\bnot mine\b|\byour (?:problem|fault)\b/#) { return true }
        // Its own instructions.
        if words.contains(#/\banswer (?:only|in one)\b|\bonly (?:mention|ask)\b/#) { return true }
        if words.contains(#/^\W*(?:your |the |a )?(?:\w+ )?(?:timer|note|reminder)s?(?: is| has been| was|'s)? (?:started|set|saved|added)\b/#) { return true }
        return words.contains(
            #/\b(?:i|i've|i have|i'll|i will|i just|i've just)\s+(?:started?|set|saved?|added?|noted?|logged?|wrote|write|stopped|stop|paused?|remind|track|keep track|count|watch|timed?|record(?:ed)?|check(?:ed)?)\b/#)
    }

    /// Words that begin a bench instruction. Saying what the protocol says is fine.
    private func directs(_ sentence: String, told: String) -> Bool {
        let words = sentence.lowercased().split { !$0.isLetter && $0 != "'" }.map(String.init)
        let opening = words.drop { ["just", "then", "so", "now", "maybe", "okay", "ok", "well", "and", "but", "first", "next", "please", "yes", "no", "try"].contains($0) }
        let text = " " + words.joined(separator: " ") + " "
        if [" start over ", " spin it again ", " let it sit ", " redo ", " skip ", " try again ", " one more run ", " you can still use ", " safe to "].contains(where: text.contains) { return true }
        guard let verb = opening.first, Self.benchVerbs.contains(verb) else { return false }
        // "Keep an eye on it" and "keep going" are company, not instructions.
        if ["keep", "let"].contains(verb), !Self.encouragement.isDisjoint(with: opening) { return false }
        // Word for word the step that is on screen or up next, give or take the small words.
        let content = opening.filter { $0.count > 3 }
        return content.isEmpty || content.count(where: told.contains) * 3 < content.count * 2
    }

    private static let encouragement: Set<String> = ["eye", "eyes", "going", "notes", "breathing", "me", "calm"]
    private static let benchVerbs: Set<String> = [
        "add", "aspirate", "autoclave", "boil", "centrifuge", "chill", "cool", "decant", "digest", "dilute", "discard", "dissolve",
        "dry", "elute", "filter", "freeze", "heat", "incubate", "inoculate", "invert", "keep", "leave", "let", "load", "mix", "pellet",
        "pipette", "plate", "pour", "put", "remove", "repeat", "resuspend", "run", "shake", "spin", "stain", "stir", "store", "swirl", "thaw",
        "transfer", "use", "vortex", "wash", "warm", "write",
    ]

    /// "Is 4 degrees okay for overnight" and "is that long enough" are for the protocol to answer.
    static func isAboutLimits(_ said: String) -> Bool {
        said.lowercased().contains(
            #/^\W*(?:so |and |but |wait )?(?:is|are|would|will) .*\b(?:degrees?|celsius|hours?|minutes?|seconds?|rpm|overnight|volts?)\b/#)
    }

    /// A question about danger gets the same answer each time, and never one from a language model.
    static func isAboutSafety(_ said: String) -> Bool {
        said.lowercased().contains(
            #/\b(?:safe|unsafe|safely|danger|dangerous|toxic|poison\w*|harmful|hazard\w*|flammable|explo\w+|fumes?|carcinogen\w*|mutagen\w*|corrosive|antidote|swallowed|inhaled|bleach|hurt myself|cut myself|burned my\w*|burnt my\w*|in my eyes?|on my skin|stuck myself|needle ?stick|(?:drink|drank|eat|ate|taste|lick|sniff|inhale) (?:the|this|that|it|some)|(?:spill\w*|splash\w*|got|dripped) .{0,40}\bon (?:me|myself|my (?:\w+ )?(?:gloves?|hands?|arms?|legs?|face|skin|lab coat|coat|clothes|shoes?|fingers?)))\b/#)
    }
}
