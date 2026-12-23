import Foundation

/// Looks for things to get ready in the words, the temperature and the speed of a step. Fixed rules,
/// and nothing that the step doesn't say.
enum PreparationFinder {
    static func find(in step: ProtocolStep) -> [Preparation] {
        var found: [Preparation] = []
        var refused: Set<Preparation.Kind> = []
        for sentence in sentences("\(step.name)\n\(step.notes)") {
            for cue in cues(in: sentence) {
                if cue.isRefused {
                    refused.insert(cue.kind)
                } else if let index = found.firstIndex(where: { $0.kind == cue.kind }) {
                    if found[index].thing == nil { found[index].thing = cue.thing }
                } else {
                    found.append(Preparation(kind: cue.kind, thing: cue.thing, quote: sentence))
                }
            }
        }
        if let fromTemperature = saved(step, found: Set(found.map(\.kind)), refused: refused) { found.append(fromTemperature) }
        return found
    }

    /// A temperature the step has saved, unless the words already covered it.
    private static func saved(
        _ step: ProtocolStep, found: Set<Preparation.Kind>, refused: Set<Preparation.Kind>
    ) -> Preparation? {
        guard let temperature = step.temperature else { return nil }
        let kind: Preparation.Kind
        if Preparation.isWarm(temperature) { kind = .heat } else if Preparation.isCold(temperature) { kind = .chill } else { return nil }
        // Only a centrifuge has a speed.
        let thing = step.speed == nil ? equipment(in: "\(step.name)\n\(step.notes)") : "centrifuge"
        guard !found.contains(kind), !refused.contains(kind), !(kind == .heat && found.contains(.warmUp)) else { return nil }
        // On ice and at 4 °C is one thing to prepare, unless there is a machine too.
        if kind == .chill, found.contains(.ice), thing == nil { return nil }
        return Preparation(kind: kind, thing: thing)
    }

    // MARK: Words

    private struct Cue {
        let kind: Preparation.Kind
        var thing: String?
        let isRefused: Bool
    }

    private static func cues(in sentence: String) -> [Cue] {
        // "Do not shake, and keep on ice" says no to one of them only.
        parts(sentence).flatMap { part -> [Cue] in
            let words = part.lowercased()
            func cue(_ kind: Preparation.Kind, _ pattern: Regex<Substring>, thing: String? = nil) -> Cue? {
                guard let match = words.firstMatch(of: pattern) else { return nil }
                return Cue(kind: kind, thing: thing, isRefused: isRefused(words[..<match.range.lowerBound], words[match.range.upperBound...]))
            }
            let machine = equipment(in: words)
            return [
                ice(in: words),
                cue(.heat, /\bpre[- ]?heat(?:s|ed|ing)?\b/, thing: machine),
                cue(.warmUp, /\bpre[- ]?warm(?:s|ed|ing)?\b|\bwarm(?:s|ed|ing)? up\b/, thing: machine),
                cue(.chill, /\bpre[- ]?(?:chill|cool)(?:s|ed|ing)?\b|\bchill(?:s|ed|ing)?\b|\bice[- ]cold\b/, thing: machine),
                // "Freeze-thaw" is something done to a sample, and nothing to prepare.
                words.contains(/\bfreeze[- \/]thaw/) ? nil : cue(.thaw, /\bthaw(?:s|ed|ing)?\b(?! cycle)/),
            ].compactMap(\.self)
        }
    }

    /// The first mention that asks for ice. "Remove from ice" is the end of it.
    private static func ice(in words: String) -> Cue? {
        let mentions = words.matches(of: /\b(?:dry )?ice\b(?![- ]cold)/).map { match in
            let before = words[..<match.range.lowerBound]
            let isTakenAway = before.contains(/\b(?:from|off|out of|remove|removing|discard)(?: of)?(?: the)? ?$/)
            return Cue(
                kind: .ice, thing: match.output.hasPrefix("dry") ? "dry ice" : nil,
                isRefused: isTakenAway || isRefused(before, words[match.range.upperBound...]))
        }
        return mentions.first { !$0.isRefused } ?? mentions.first
    }

    private static func isRefused(_ before: Substring, _ after: Substring) -> Bool {
        before.contains(/\b(?:no|not|never|without|avoid|cannot|instead of|rather than|don['’]t|doesn['’]t)\b/)
            || after.contains(/^ (?:is |are )?(?:not|n['’]t) (?:needed|required|necessary)/)
    }

    private static func equipment(in words: String) -> String? {
        words.lowercased()
            .firstMatch(of: /\b(?:heat(?:ing)? block|water bath|incubator|oven|hot ?plate|thermocycler|thermal cycler|centrifuge|microfuge)\b/)
            .map { String($0.output) }
    }

    /// Not at the point in "4.5".
    private static func sentences(_ text: String) -> [String] {
        text.split(separator: /[;\n]+|\.(?=\s|$)/).map { String($0).trimmed }.filter { !$0.isEmpty }
    }

    private static func parts(_ sentence: String) -> [Substring] {
        sentence.split(separator: /,|\b(?:and|but|then)\b/.ignoresCase())
    }
}
