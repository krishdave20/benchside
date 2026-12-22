import Lexicon

/// Dilutions, weighed solutions, percentages and gels.
struct SolutionRules: Sendable {
    let finder: ReagentFinder

    private enum Role { case stock, target }
    private typealias Found = (index: Int, value: RecordedValue)

    /// Reagents that are measured by volume. Other known reagents are weighed.
    private static let liquids: Set = ["glycerol", "DMSO", "beta-mercaptoethanol", "acetic acid", "FBS"]

    func parse(_ elements: [Element], _ words: [String]) -> CalculationDraft? {
        let match = finder.find(in: elements)
        var draft = CalculationDraft(.dilution, elements)
        if let match {
            draft.used.formUnion(match.elements)
            draft.request = CalculationRequest(kind: .dilution, reagent: match.term, form: match.form)
        }
        let isGel = match?.term.canonical == "agarose" || match == nil && words.contains("gel")
        let concentrations = concentrations(draft)
        if concentrations.isEmpty, !isGel, let ratio = ratio(draft, words) { return ratio }
        guard !concentrations.isEmpty || match != nil || isGel, !concentrations.isEmpty || !draft.volumes().isEmpty
        else { return nil }
        if let heard = match?.heard, let term = match?.term {
            draft.issues.append(.possibleMishearing(heard: heard, meant: term.canonical))
        }

        if let match, case let others = finder.others(than: match, in: elements), !others.isEmpty {
            draft.issues.append(.severalReagents([match.term.canonical] + others))
        }
        // The pH of a buffer does not change how much of it to use.
        for index in elements.indices.dropLast() where elements[index].text == "ph" && elements[index + 1].number != nil {
            draft.used.formUnion([index, index + 1])
        }

        if isGel {
            draft = weighed(.agaroseGel, draft, concentrations)
            draft.request.reagent = nil
        } else {
            let roles = roles(concentrations, draft, match)
            draft = place(roles.stock, roles.target, in: draft)
        }
        return typed(draft)
    }

    /// "Dilute 1:100 in 5 mL". One part in 100 is the same sum as taking a 100X stock to 1X.
    private func ratio(_ start: CalculationDraft, _ words: [String]) -> CalculationDraft? {
        guard words.contains(where: { ["dilute", "diluted", "dilution"].contains($0) }) else { return nil }
        var draft = start
        InstrumentRules().takeFactor(.stockConcentration, in: &draft)
        guard case .dilutionFactor(let factor)? = draft.request[.stockConcentration], factor.baseValue > 1
        else { return nil }
        draft.request.known = [
            RecordedItem(.stockConcentration, FoldConcentration(factor.baseValue, .fold)),
            RecordedItem(.targetConcentration, FoldConcentration(1, .fold)),
        ]
        draft.issues.append(.assumedDilution(factor))
        if let volume = draft.volumes().first { draft.setVolume(.finalVolume, volume) }
        return draft
    }

    // MARK: Concentrations

    private func concentrations(_ draft: CalculationDraft) -> [Found] {
        draft.candidates { value -> RecordedValue? in
            switch value {
            case .massConcentration, .molarConcentration, .foldConcentration, .percent: value
            default: nil
            }
        }.map { ($0.index, $0.value) }
    }

    /// Works out which concentration is the stock. At most one of each is returned, and any
    /// others stay unused, so they are reported.
    private func roles(
        _ found: [Found], _ draft: CalculationDraft, _ match: ReagentFinder.Match?
    ) -> (stock: Found?, target: Found?) {
        var stock: Found?
        var target: Found?
        // Clear words first: "from 10X", "at 1 mM".
        var open: [Found] = []
        for item in found {
            switch role(of: item, draft, match) {
            case .stock? where stock == nil: stock = item
            case .target? where target == nil: target = item
            case nil: open.append(item)
            default: break
            }
        }
        // Then position. "How much 5 M NaCl" names the bottle, unless a stock was given.
        let isBeforeReagent = { (item: Found) in match?.elements.lowerBound == item.index + 1 }
        if let bottle = open.first(where: isBeforeReagent) {
            if stock == nil { stock = bottle } else if target == nil { target = bottle }
            open.removeAll(where: isBeforeReagent)
        }
        if found.count == 1, let item = open.first {
            if case .foldConcentration(let fold) = item.value, fold.baseValue > 1 { return (item, nil) }
            return (nil, item)
        }
        // With no other clue, the first one is the stock: "dilute 10 mM to 100 µM".
        for item in open {
            // "And 100X kan" belongs to the other reagent, so leave it unused.
            if let other = finder.match(draft.elements, at: item.index + 1), other.term != match?.term { continue }
            if stock == nil, target.map({ item.index < $0.index }) ?? true {
                stock = item
            } else if target == nil {
                target = item
            }
        }
        return (stock, target)
    }

    private func role(of item: Found, _ draft: CalculationDraft, _ match: ReagentFinder.Match?) -> Role? {
        let before = draft.word(before: item.index)
        let after = draft.word(after: item.index)
        if after == "stock" || ["from", "stock", "using", "with"].contains(before) { return .stock }
        if describesStock(item.index, draft) { return .stock }
        if let match, match.elements.lowerBound == item.index + 1 {
            let end = match.elements.upperBound
            if end < draft.elements.count, draft.elements[end].text == "stock" { return .stock }
        }
        if ["at", "to", "final", "reach", "get", "give"].contains(before) || after == "final" { return .target }
        // "500 mL of 1X TAE" is what gets made.
        if before == "of", item.index >= 2, draft.elements[item.index - 2].measurement != nil { return .target }
        return nil
    }

    /// "My stock is 50 mg/mL", "stock concentration is at 50 mg/mL". Needs the "is", because
    /// "10 mM stock at 100 µM" gives the target.
    private func describesStock(_ index: Int, _ draft: CalculationDraft) -> Bool {
        let linking: Set = ["is", "was", "at", "concentration", "solution", "strength"]
        let skipped = draft.elements[..<index].reversed().prefix { linking.contains($0.text) }
        guard skipped.contains(where: { ["is", "was"].contains($0.text) }) else { return false }
        let position = index - skipped.count - 1
        return position >= 0 && ["stock", "stocks"].contains(draft.elements[position].text)
    }

    // MARK: Choosing the calculation

    private func place(_ stock: Found?, _ target: Found?, in start: CalculationDraft) -> CalculationDraft {
        var draft = start
        let volumes = draft.volumes()
        let found = [stock, target].compactMap { $0 }
        let asksForConcentration = draft.says("concentration") && draft.says("final", "what", "what's", "whats")
        if asksForConcentration, found.count == 1, volumes.count >= 2 {
            set(.stockConcentration, found[0], in: &draft)
            draft.setVolume(.stockVolume, volumes[0])
            draft.setVolume(.finalVolume, volumes[1])
            return draft
        }
        guard let reagent = draft.request.reagent else {
            if let target, stock == nil { return single(target, start) }
            return dilution(stock, target, start)
        }
        let isAntibiotic = reagent.category == .antibiotic
        let isMassOnly = found.allSatisfy { if case .massConcentration = $0.value { true } else { false } }
        if isAntibiotic, isMassOnly {
            draft = change(start, to: .workingConcentration)
            if let stock { set(.stockConcentration, stock, in: &draft) }
            if let target { set(.targetConcentration, target, in: &draft) }
            if let volume = volumes.first { draft.setVolume(.finalVolume, volume) }
            return draft
        }
        if stock != nil { return dilution(stock, target, start) }
        if let target { return single(target, start) }
        return weighed(.molarity, start, [])
    }

    /// One concentration that is not a stock: something to weigh out or measure.
    private func single(_ target: Found, _ start: CalculationDraft) -> CalculationDraft {
        switch target.value {
        case .molarConcentration: weighed(.molarity, start, [target])
        case .percent: weighed(.percentSolution, start, [target])
        default: dilution(nil, target, start)
        }
    }

    private func dilution(_ stock: Found?, _ target: Found?, _ start: CalculationDraft) -> CalculationDraft {
        var draft = change(start, to: .dilution)
        if let stock { set(.stockConcentration, stock, in: &draft) }
        if let target {
            if let stock, !areComparable(stock.value, target.value) {
                draft.issues.append(.mismatchedUnits)
            } else {
                set(.targetConcentration, target, in: &draft)
            }
        } else if case .foldConcentration? = stock?.value {
            // A 100X stock is made to be used at 1X.
            draft.request.known.append(RecordedItem(.targetConcentration, FoldConcentration(1, .fold)))
        }
        if let volume = draft.volumes().first { draft.setVolume(.finalVolume, volume) }
        return draft
    }

    private func areComparable(_ a: RecordedValue, _ b: RecordedValue) -> Bool {
        if case .percent = a, case .percent = b { return true }
        return ConcentrationPair(stock: a, target: b) != nil
    }

    private func weighed(
        _ kind: CalculationKind, _ start: CalculationDraft, _ found: [Found]
    ) -> CalculationDraft {
        var draft = change(start, to: kind)
        for item in found {
            switch item.value {
            case .percent where kind != .molarity: set(.percent, item, in: &draft)
            case .molarConcentration where kind == .molarity: set(.concentration, item, in: &draft)
            default: continue
            }
            break
        }
        if kind == .molarity {
            let masses = draft.candidates { value -> RecordedValue? in
                if case .mass = value { value } else { nil }
            }.filter { $0.isSettled || ["g", "gs"].contains(draft.elements[$0.index].measurement?.unit.lowercased()) }
            if let mass = masses.first { draft.set(.mass, mass.value, from: mass.index) }
        }
        if let volume = draft.volumes().first { draft.setVolume(.volume, volume) }
        return draft
    }

    private func set(_ field: Field, _ item: Found, in draft: inout CalculationDraft) {
        if case .percent(let value) = item.value {
            draft.setPercent(field, value, from: item.index)
        } else {
            draft.set(field, item.value, from: item.index)
            draft.assumeUnit(item.index, item.value)
        }
    }

    private func change(_ draft: CalculationDraft, to kind: CalculationKind) -> CalculationDraft {
        var draft = draft
        draft.request = CalculationRequest(kind: kind, reagent: draft.request.reagent, form: draft.request.form)
        return draft
    }

    /// Gives percentages their type where the reagent settles it.
    private func typed(_ start: CalculationDraft) -> CalculationDraft {
        var draft = start
        let words = draft.elements.map(\.text)
        if draft.request.kind == .agaroseGel {
            draft.request.settlePercents(asVolume: false)
        } else if let spoken = PercentWords.isVolume(words) {
            draft.request.settlePercents(asVolume: spoken)
        } else if let reagent = draft.request.reagent {
            draft.request.settlePercents(asVolume: Self.liquids.contains(reagent.canonical))
        }
        return draft
    }
}

enum PercentWords {
    /// "Weight per volume", "w/v", "by volume" and so on. Nil if none was said.
    static func isVolume(_ words: [String]) -> Bool? {
        let text = " \(words.joined(separator: " ")) "
        if ["w / v", "w v", "weight per volume", "weight by volume", "weight to volume", "by weight", "weight volume"]
            .contains(where: { text.contains(" \($0) ") })
        {
            return false
        }
        if ["v / v", "v v", "volume per volume", "volume by volume", "volume to volume", "by volume", "volume volume"]
            .contains(where: { text.contains(" \($0) ") })
        {
            return true
        }
        return nil
    }
}

extension CalculationRequest {
    mutating func settlePercents(asVolume isVolume: Bool) {
        for percent in untypedPercents {
            let value: RecordedValue =
                isVolume
                ? .percentVolumeVolume(PercentVolumeVolume(percent.value, .percent))
                : .percentWeightVolume(PercentWeightVolume(percent.value, .percent))
            known.append(RecordedItem(percent.field, value, name: nil))
        }
        untypedPercents = []
    }
}
