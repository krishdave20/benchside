import Lexicon

/// Finds which lexicon reagent a sentence is about, and which salt or hydrate of it.
struct ReagentFinder: Sendable {
    struct Match {
        let term: Term
        let form: String?
        /// Positions in the element list.
        let elements: Range<Int>
        /// Set if the recognizer probably wrote the wrong word.
        let heard: String?
    }

    let lexicon: LabLexicon

    /// Common words a recognizer writes for short reagent names. Only used inside a
    /// calculation that names no other reagent, and always read back for a yes.
    private static let mishearings = [
        "can": "kanamycin", "con": "kanamycin", "cannes": "kanamycin", "gone": "kanamycin", "gun": "kanamycin",
        "ham": "ampicillin", "lamp": "ampicillin", "tat": "tetracycline", "ted": "tetracycline",
        "calm": "chloramphenicol", "camp": "chloramphenicol", "speck": "spectinomycin", "card": "carbenicillin",
        "crab": "carbenicillin", "carbon": "carbenicillin", "jen": "gentamicin", "jent": "gentamicin",
        "tree": "Tris", "trees": "Tris", "tries": "Tris", "truce": "Tris", "trace": "Tris", "agoros": "agarose",
    ].merging(Scanner.runTogether.map { ($0, "ampicillin") }) { first, _ in first }
    /// General words that are in the lexicon but never the thing being dissolved.
    private static let general: Set = ["primer", "plasmid"]

    /// The other reagents named in a sentence, not counting media.
    func others(than found: Match, in elements: [Element]) -> [String] {
        let names = elements.indices.filter { !found.elements.contains($0) }
            .compactMap { match(elements, at: $0)?.term }
            .filter { $0.category != .medium && $0 != found.term }.map(\.canonical)
        return Set(names).sorted()
    }

    func find(in elements: [Element]) -> Match? {
        let matches = elements.indices.compactMap { match(elements, at: $0) }
        // "In LB" names what the reagent goes into, so "how much can for 250 mL of LB" is about kan.
        return matches.first { $0.term.category != .medium } ?? mishearing(elements) ?? matches.first
    }

    func match(_ elements: [Element], at start: Int) -> Match? {
        for length in [4, 3, 2, 1] where start + length <= elements.count {
            let range = start..<start + length
            guard elements[range].allSatisfy(\.isWord) else { continue }
            let phrase = elements[range].map(\.text).joined(separator: " ")
            let term = lexicon.terms(matching: phrase).first {
                [.antibiotic, .inducer, .reagent, .buffer, .medium, .enzyme].contains($0.category)
                    && !Self.general.contains($0.canonical)
            }
            if let term {
                let words = elements.filter(\.isWord).map(\.text)
                return Match(term: term, form: Self.form(of: term, in: words), elements: range, heard: nil)
            }
        }
        return nil
    }

    private func mishearing(_ elements: [Element]) -> Match? {
        for (index, element) in elements.enumerated() where element.isWord {
            let next = index + 1 < elements.count ? elements[index + 1].text : ""
            // "Can I" and "can you" are ordinary English.
            guard let meant = Self.mishearings[element.text], !["i", "we", "you", "it", "be"].contains(next),
                let term = lexicon.terms(matching: meant).first
            else { continue }
            return Match(term: term, form: nil, elements: index..<index + 1, heard: element.text)
        }
        return soundalike(elements)
    }

    /// "How much hundred x car for 30 mils": a word where a drug name belongs, one letter away
    /// from exactly one of them.
    private func soundalike(_ elements: [Element]) -> Match? {
        let names = lexicon.terms.filter { $0.category == .antibiotic }.flatMap { term in
            ([term.canonical] + term.spokenVariants).map { (term, Array($0.lowercased())) }
        }
        for index in elements.indices.dropFirst().dropLast() where elements[index].isWord {
            let isAfterStrength = elements[index - 1].measurement?.candidates.contains {
                if case .foldConcentration = $0 { true } else { false }
            } ?? false
            guard isAfterStrength || elements[index - 1].text == "much", ["for", "in"].contains(elements[index + 1].text)
            else { continue }
            let word = Array(elements[index].text)
            guard word.count >= 3 else { continue }
            let near = names.filter { $0.1.first == word.first && SoundsLike.distance($0.1, word) == 1 }
            // A lost ending is likelier than a swapped letter, so "car" is "carb" before "cam".
            let cutShort = near.filter { $0.1.starts(with: word) }
            let close = (cutShort.isEmpty ? near : cutShort).map(\.0)
            guard let term = close.first, close.allSatisfy({ $0 == term }) else { continue }
            return Match(term: term, form: nil, elements: index..<index + 1, heard: elements[index].text)
        }
        return nil
    }

    private static let vague: Set = ["free", "salt", "a"]

    /// The one form that shares the most telling words with what was said, or nil.
    static func form(of term: Term, in spoken: [String]) -> String? {
        guard term.chemicalForms.count > 1 else { return nil }
        let words = Set(spoken.map { $0 == "hcl" ? "hydrochloride" : $0 })
        let name = Set(term.canonical.lowercased().split(separator: " ").map(String.init))
        let scores = term.chemicalForms.map { form in
            Set(form.name.lowercased().split(separator: " ").map(String.init))
                .subtracting(vague).subtracting(name).intersection(words).count
        }
        guard let best = scores.max(), best > 0, scores.filter({ $0 == best }).count == 1,
            let index = scores.firstIndex(of: best)
        else { return nil }
        return term.chemicalForms[index].name
    }
}
