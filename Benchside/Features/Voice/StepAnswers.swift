import Foundation

/// Answers about a protocol, in the protocol's own words. A number is only ever read out of the saved
/// text, and what is not there is nil.
@MainActor struct StepAnswers {
    let item: FollowedRun
    private let words = StepWords()
    private var protocols: ProtocolText { words.protocols }

    init(_ item: FollowedRun) { self.item = item }

    /// A saved sentence, and the step it is in.
    struct Place: Hashable {
        let index: Int
        let sentence: String
    }

    private var steps: [RunStep] { item.run.steps }
    private var current: Int? { item.run.current.flatMap { step in steps.firstIndex { $0.id == step.id } } }

    /// Nil if the protocol does not say.
    func answer(_ question: StepQuestion) -> Conversation.Reply? {
        switch question {
        case .howLong(let about): fact(about) { ($0.timer.map(protocols.timer), StepWaits.mentionsTime) }
        case .temperature(let about): fact(about) { ($0.temperature.map(protocols.fact), Self.mentionsTemperature) }
        case .speed(let about): fact(about) { ($0.speed.map(protocols.fact), Self.mentionsSpeed) }
        case .howMuch(let thing): howMuch(WordMatch(words: thing))
        case .needs(let thisStep): needs(thisStep: thisStep)
        case .stepWith(let thing): stepWith(WordMatch(words: thing))
        case .stepsLeft: stepsLeft
        case .start: nil
        }
    }

    // MARK: Times, temperatures and speeds

    /// The saved number, and then every sentence of the step that says one.
    private func fact(
        _ about: [String], _ find: @escaping (ProtocolStep) -> (saved: ProtocolText.Fact?, says: (String) -> Bool)
    ) -> Conversation.Reply? {
        func reply(_ index: Int) -> Conversation.Reply? {
            let step = steps[index].step
            let (saved, says) = find(step)
            let sentences = step.sentences.filter(says)
            guard saved != nil || !sentences.isEmpty else { return nil }
            // The sentence often holds the saved number already.
            let extra = saved.flatMap { fact in sentences.contains { Self.plain($0).contains(Self.plain(fact.screen)) } ? nil : fact }
            return line(index, [extra?.screen] + sentences, spoken: [extra?.spoken] + sentences)
        }
        guard let current else { return nil }
        if about.isEmpty { return reply(current) }
        let match = WordMatch(words: about)
        // The step in front first, then the others in order.
        let order = [current] + steps.indices.filter { $0 != current }
        return order.lazy.filter { match.fits(steps[$0].step.name + " " + steps[$0].step.notes) }.compactMap(reply).first
    }

    private static func mentionsTemperature(_ sentence: String) -> Bool {
        sentence.contains(/\d\s*(?:°\s*C?|℃|degrees)|\broom\s+temp|\bon\s+ice\b|\bRT\b/.ignoresCase())
    }

    private static func mentionsSpeed(_ sentence: String) -> Bool {
        sentence.contains(/\d\s*(?:rpm\b|×\s*g\b|x\s*g\b|xg\b)|\b(?:full|maximum|max|top|low)\s+speed\b/.ignoresCase())
    }

    private static func plain(_ text: String) -> String { text.filter { !$0.isWhitespace && $0 != "," }.lowercased() }

    // MARK: Amounts and materials

    private func howMuch(_ thing: WordMatch) -> Conversation.Reply? {
        guard let current else { return nil }
        func inStep(_ index: Int) -> Conversation.Reply? {
            // A number that is part of a name, as in "buffer P2", is no amount.
            let found = steps[index].step.sentences.filter { thing.fits($0) && $0.contains(/(?:^|[\s(~])\d/) }
            return found.isEmpty ? nil : line(index, found)
        }
        if let reply = inStep(current) { return reply }
        let listed = item.run.original.materials.filter { thing.fits($0.name) && ($0.amount != nil || $0.concentration != nil || !$0.notes.isBlank) }
        if !listed.isEmpty { return materials(listed) }
        return steps.indices.lazy.filter { $0 != current }.compactMap(inStep).first
    }

    private func needs(thisStep: Bool) -> Conversation.Reply? {
        let all = item.run.original.materials
        guard thisStep, let current else { return all.isEmpty ? nil : materials(all) }
        let step = steps[current].step
        let named = all.filter { WordMatch(words: Tokenizer.tokens(in: $0.name).map(\.word)).fits(step.name + " " + step.notes) }
        // Without a list, the step itself says what goes in.
        return named.isEmpty ? words.whole(step, in: item.run) : materials(named)
    }

    private func materials(_ list: [Material]) -> Conversation.Reply {
        func line(_ material: Material, spoken: Bool) -> String {
            [material.name, protocols.material(material, spoken: spoken), material.notes].filter { !$0.isBlank }.joined(separator: ", ")
        }
        return words.sentences(list.map { line($0, spoken: false) }, spoken: list.map { line($0, spoken: true) })
    }

    // MARK: Finding a step

    private func stepWith(_ thing: WordMatch) -> Conversation.Reply? {
        let named = steps.indices.filter { thing.fits(steps[$0].step.name) }
        let found = named.isEmpty ? steps.indices.filter { thing.fits(steps[$0].step.name + " " + steps[$0].step.notes) } : named
        guard let first = found.first else { return nil }
        if found.count == 1, let sentence = steps[first].step.sentences.first(where: thing.fits), sentence != steps[first].step.name {
            return words.sentences([title(first), sentence])
        }
        return words.sentences(found.map(title))
    }

    private func title(_ index: Int) -> String { Copy.text("protocol.say.step", String(index + 1), steps[index].step.name) }

    private var stepsLeft: Conversation.Reply? {
        let left = item.run.stepsLeft
        return left == 0 ? words.end : .init(protocols.counted("protocol.say.left", left))
    }

    /// Sentences as they were saved, with the step they are from if it is not the one in front.
    private func line(_ index: Int, _ sentences: [String?], spoken: [String?]? = nil) -> Conversation.Reply {
        let opening = index == current ? nil : title(index)
        return words.sentences([opening] + sentences, spoken: [opening] + (spoken ?? sentences))
    }

    // MARK: For the model, which only points

    /// Every sentence of the protocol, the step in front first. Capped, because the model reads slowly.
    var places: [Place] {
        guard let current else { return [] }
        let order = [current] + steps.indices.filter { $0 > current } + steps.indices.filter { $0 < current }
        return Array(order.flatMap { index in steps[index].step.sentences.map { Place(index: index, sentence: $0) } }.prefix(60))
    }

    func reply(_ place: Place) -> Conversation.Reply {
        guard steps.indices.contains(place.index) else { return .init(Copy.text("protocol.say.missing")) }
        return line(place.index, [place.sentence])
    }
}
