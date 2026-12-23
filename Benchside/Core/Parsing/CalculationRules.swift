import Lexicon

/// Decides which calculator a question belongs to. The rules for each group of calculators
/// are in `SolutionRules` and `InstrumentRules`.
struct CalculationRules: Sendable {
    let lexicon: LabLexicon

    private static let cues: Set = [
        "calculate", "calculation", "dilute", "dilution", "convert", "resuspend", "dissolve", "split", "make",
        "prepare", "doubling", "cfu", "colonies", "growth", "molarity", "mix", "mastermix", "need",
    ]
    private static let openings = [
        "how much", "how many", "what is", "what's", "whats", "what rpm", "what speed", "what force", "what volume",
        "what mass", "how fast", "how do i", "how would i", "work out", "figure out", "what concentration", "what rcf",
        "what do i add", "what should i add", "what do i put", "what do i need",
    ]

    func parse(_ utterance: Utterance, _ elements: [Element]) -> Utterance.Result? {
        let words = utterance.words
        let isAsked = Self.openings.contains(where: utterance.starts)
        // "How much amp did I add" is about the past, so it is not a calculation.
        let isPast = words.contains { ["did", "was", "were", "added", "used"].contains($0) }
        let hasCue = words.contains(where: Self.cues.contains)
            || elements.contains { if case .count(_, .colonies) = $0.kind { true } else { false } }
        guard isAsked || hasCue, !isPast else { return nil }
        guard elements.contains(where: { !$0.isWord }) else { return withoutNumbers(utterance, elements) }

        func says(_ phrase: String) -> Bool {
            " \(words.joined(separator: " ")) ".contains(" \(phrase) ")
        }
        var draft: CalculationDraft?
        let instruments = InstrumentRules()
        if says("serial") || says("dilution series") {
            draft = instruments.serialDilution(elements)
        } else if says("master mix") || says("mastermix") {
            draft = instruments.masterMix(elements)
        } else if says("cfu") || elements.contains(where: { if case .count(_, .colonies) = $0.kind { true } else { false } }) {
            draft = instruments.colonyCount(elements)
        } else if words.first == "split" || says("how do i split") {
            draft = instruments.split(elements)
        } else if says("doubling") || says("growth rate") {
            draft = instruments.growth(elements)
        } else if isCentrifuge(elements, words) {
            draft = instruments.centrifuge(elements)
        } else if elements.contains(where: { $0.measurement?.unit == "OD" || $0.isOpticalDensity }) {
            draft = instruments.cultureDensity(elements)
        } else if says("resuspend") || elements.contains(where: \.isAmount) {
            draft = instruments.primerResuspension(elements)
        } else {
            draft = SolutionRules(finder: ReagentFinder(lexicon: lexicon)).parse(elements, words)
        }
        return draft?.finish(lexicon)
    }

    /// "How much amp?" names an antibiotic and nothing else, so everything else gets asked for.
    /// Only for antibiotics, which are nearly always added from a stock.
    private func withoutNumbers(_ utterance: Utterance, _ elements: [Element]) -> Utterance.Result? {
        guard utterance.starts(with: "how much"),
            let match = ReagentFinder(lexicon: lexicon).find(in: elements), match.term.category == .antibiotic,
            match.heard == nil, elements.count <= match.elements.upperBound + 3
        else { return nil }
        var draft = CalculationDraft(.dilution, elements)
        draft.used.formUnion(match.elements)
        draft.request = CalculationRequest(kind: .dilution, reagent: match.term, form: match.form)
        return draft.finish(lexicon)
    }

    /// "g" is grams everywhere except next to a speed, a radius or a spin.
    private func isCentrifuge(_ elements: [Element], _ words: [String]) -> Bool {
        elements.contains { element in
            guard let candidates = element.measurement?.candidates else { return false }
            return candidates.contains { if case .speed = $0 { true } else { false } }
                || candidates.allSatisfy { if case .force = $0 { true } else { false } }
        } || words.contains { ["rpm", "rcf", "radius", "rotor", "spin", "centrifuge"].contains($0) }
    }
}

extension Element {
    fileprivate var isOpticalDensity: Bool {
        measurement?.candidates.contains { if case .opticalDensity = $0 { true } else { false } } ?? false
    }

    fileprivate var isAmount: Bool {
        measurement?.candidates.contains { if case .amount = $0 { true } else { false } } ?? false
    }
}
