import Foundation
import Lexicon

/// Puts back a word by its place in the sentence and its sound. After "dilute 100" comes a
/// concentration, so "million roller" there is "millimolar". It knows no phrases, only what kind of
/// word belongs where, the lexicon and the person's own names.
///
/// Only for speech, and only a suggestion: whatever comes out of here has to be asked about.
extension IntentParser {
    /// Up to two sentences, the likelier one first. Empty if everything fits already, or if nothing
    /// sounds close.
    func soundRepairs(_ text: String, names: [String]) -> [String] {
        var words = withDigits(withoutMillions(text)).split(separator: " ").map(String.init)
        guard words.count > 2 else { return [] }
        let before = withDigits(text).split(separator: " ").map(String.init)
        fixUnits(&words)
        let found = named(words.joined(separator: " "), names)
        if !found.isEmpty { return found }
        return words == before ? [] : [words.joined(separator: " ")]
    }

    // MARK: Units

    /// "50 million roller" is 50 millimolar, not fifty million of something. This comes before the
    /// numbers are read, so that a misheard unit never ends up in one.
    private func withoutMillions(_ text: String) -> String {
        var words = text.split(separator: " ").map(String.init)
        var index = 1
        while index + 1 < words.count {
            let next = words[index + 1].trimmingCharacters(in: .punctuationCharacters)
            if ["million", "billion"].contains(words[index].lowercased()), next.first?.isLetter == true,
                SoundCode(words[index] + next).distance(to: SoundCode("millimolar")) <= 0.3
            {
                words.replaceSubrange(index...(index + 1), with: ["millimolar"])
            }
            index += 1
        }
        return words.joined(separator: " ")
    }

    private enum Slot {
        case volume, concentration, amount

        var units: [(name: String, meaning: String)] {
            switch self {
            case .volume: [("mils", "mils"), ("milliliters", "mils"), ("microliters", "microliters"), ("liters", "liters"), ("liter", "liters")]
            case .concentration: ["molar", "millimolar", "micromolar", "nanomolar"].map { ($0, $0) }
            case .amount: ["nanomoles", "picomoles", "micromoles"].map { ($0, $0) }
            }
        }

        func holds(_ value: RecordedValue) -> Bool {
            switch (self, value) {
            case (.volume, .volume), (.amount, .amount), (.amount, .mass): true
            case (.concentration, .molarConcentration), (.concentration, .massConcentration), (.concentration, .foldConcentration),
                (.concentration, .percentWeightVolume), (.concentration, .percentVolumeVolume), (.concentration, .percent),
                (.concentration, .opticalDensity): true
            default: false
            }
        }
    }

    private static let joining: Set = ["to", "in", "for", "of", "with", "at", "from", "a", "the", "and"]

    private func fixUnits(_ words: inout [String]) {
        func plain(_ index: Int) -> String { words[index].lowercased().trimmingCharacters(in: .punctuationCharacters) }
        func isNumber(_ index: Int) -> Bool { NumberReader.read(Tokenizer.tokens(in: words[index]), at: 0) != nil && words[index].first?.isNumber == true }
        let all = words.indices.map(plain)
        // The word in front of the first number says what is asked for.
        if let first = words.indices.first(where: isNumber), (1...3).contains(first), all.contains("to"),
            SoundCode(all[..<first].joined()).distance(to: SoundCode("dilute")) <= 0.35, all[..<first] != ["dilute"]
        {
            words.replaceSubrange(..<first, with: ["dilute"])
        }
        let start = words.first?.lowercased() ?? ""
        let isPrimer = words.contains { SoundCode($0).distance(to: SoundCode("primer")) <= 0.2 }
        var numbers = words.indices.filter(isNumber)
        let slots: [Slot]
        if start == "dilute" {
            slots = [.concentration, .concentration, .volume]
        } else if isPrimer, numbers.count == 2 {
            slots = [.amount, .concentration]
        } else if words.contains(where: { $0.lowercased().hasPrefix("gram") }), numbers.count == 2 {
            slots = [.volume, .concentration]
        } else if start == "how", numbers.count > 0, all.contains("for") {
            // Only the last one is surely a volume. The others are strengths and percents.
            numbers = [numbers[numbers.count - 1]]
            slots = [.volume]
        } else {
            return
        }
        // From the end, so that the positions in front stay right.
        for (index, slot) in zip(numbers, slots).reversed() { fixUnit(after: index, slot, &words) }
    }

    private func fixUnit(after index: Int, _ slot: Slot, _ words: inout [String]) {
        let rest = words[(index + 1)...].prefix { !Self.joining.contains($0.lowercased()) && $0.first?.isNumber != true }.prefix(3)
        guard let first = rest.first, first != "%" else { return }
        let read = Scanner(units: UnitReader(lexicon: lexicon)).elements(Utterance("\(words[index]) \(first)").trimmed).first
        if read?.measurement?.candidates.contains(where: slot.holds) == true { return }
        let fits = (1...rest.count).compactMap { count -> (count: Int, unit: String, distance: Double)? in
            let heard = SoundCode(rest.prefix(count).joined())
            return slot.units.map { (count, $0.meaning, heard.distance(to: SoundCode($0.name))) }.min { $0.2 < $1.2 }
        }
        guard let best = fits.min(by: { $0.distance < $1.distance }), best.distance <= 0.45 else { return }
        words.replaceSubrange((index + 1)...(index + best.count), with: [best.unit])
    }

    // MARK: Names

    private static let strengthSlot = #"^how much (?:[\d.]+ ?x|hundred|thousand|\d+) (?:x )?(?:of )?(\D+?) (?:for|in) "#
    private static let amountSlot = #"^how much (\D+?) (?:for|in) "#
    private static let gramsSlot = #"\bgrams? of (\D+?) (?:for|in|to) "#

    private func named(_ text: String, _ names: [String]) -> [String] {
        switch parse(text).intent {
        case .calculate(let request): return request.reagent == nil ? withReagent(text) : []
        case .unrecognized: return withReagent(text)
        case .timeLeft(let name?), .stopTimer(let name?), .pauseTimer(let name?), .resumeTimer(let name?), .startProtocol(let name):
            return withName(text, name, among: names, within: 0.4)
        case .thing(let request) where request.action != .make:
            return request.name.map { withName(text, $0, among: names, within: 0.4) } ?? []
        // A new timer can have any name, so it has to be a word nobody uses at the bench.
        case .startNamedTimer(let name?, _) where !name.split(separator: " ").contains(where: { lexicon.knows(word: String($0)) }):
            let bench = lexicon.benchPhrases.filter { $0.split(separator: " ").count <= 2 }
            return withName(text, name, among: names + bench, within: 0.4)
        default: return []
        }
    }

    private func withReagent(_ text: String) -> [String] {
        let slots: [(pattern: String, categories: Set<Lexicon.Category>)] = [
            (Self.strengthSlot, [.antibiotic]), (Self.amountSlot, [.antibiotic, .inducer]), (Self.gramsSlot, [.reagent]),
        ]
        for slot in slots {
            guard let range = Self.group(slot.pattern, in: text) else { continue }
            guard lexicon.terms(matching: String(text[range])).isEmpty else { return [] }
            if text.contains("%") || text.contains("percent") {
                // A percentage is no working strength, so no antibiotic. A gel can be of something
                // other than agarose, so it has to sound like it.
                let gel = [(name: "agarose", meaning: "agarose")]
                return SoundCode.closest(to: String(text[range]), among: gel, within: 0.45)
                    .map { text.replacingCharacters(in: range, with: $0) }
            }
            let names = lexicon.terms.filter { slot.categories.contains($0.category) }.flatMap { term in
                ([term.canonical] + term.spokenVariants).map { (name: $0, meaning: term.canonical) }
            }
            return SoundCode.closest(to: String(text[range]), among: names, within: 0.45).map { text.replacingCharacters(in: range, with: $0) }
        }
        return []
    }

    private static func group(_ pattern: String, in text: String) -> Range<String.Index>? {
        guard let pattern = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
            let match = pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
        else { return nil }
        return Range(match.range(at: 1), in: text)
    }

    private func withName(_ text: String, _ heard: String, among names: [String], within limit: Double) -> [String] {
        let known = names.map { (name: $0.lowercased(), meaning: $0) }
        guard !known.contains(where: { $0.name.contains(heard.lowercased()) }),
            let range = text.range(of: heard, options: [.caseInsensitive, .diacriticInsensitive, .backwards])
        else { return [] }
        return SoundCode.closest(to: heard, among: known, within: limit).map { text.replacingCharacters(in: range, with: $0) }
    }

    // MARK: Teens and tens

    /// "Fifteen" and "fifty" are the pair that is mixed up most. Nil if there is none in it, or more
    /// than one.
    func otherNumber(_ text: String) -> String? {
        var words = withDigits(text).split(separator: " ").map(String.init)
        let places = words.indices.filter { index in
            Int(words[index]).map { (13...19).contains($0) || (30...90).contains($0) && $0.isMultiple(of: 10) } ?? false
        }
        guard places.count == 1, let number = Int(words[places[0]]) else { return nil }
        words[places[0]] = String(number < 20 ? (number - 10) * 10 : number / 10 + 10)
        return words.joined(separator: " ")
    }
}
