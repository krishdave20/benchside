/// Replies to a question about a thing, such as "fifty milligrams per mil" or "the second one".
extension ThingRules {
    /// The request with the answer filled in. Nil if the reply does not answer the question.
    func answer(
        _ transcript: String, to field: ThingRequest.Field, choices: [ThingRequest.Choice], in request: ThingRequest
    ) -> ThingRequest? {
        let tokens = Utterance(transcript).trimmed
        guard !tokens.isEmpty else { return nil }
        var request = request
        if !choices.isEmpty {
            guard let choice = Self.pick(tokens, from: choices) else { return nil }
            request.picked[field] = choice.id
            return request
        }
        switch field {
        case .concentration:
            guard let detail = Self.saysNone(tokens) ? .noConcentration : concentration(tokens, in: request) else { return nil }
            request.details[.concentration] = detail
        case .madeOn:
            guard let (day, _) = days.read(tokens) else { return nil }
            request.details[.madeOn] = day
        case .count, .thaws:
            guard let number = NumberReader.read(tokens, at: 0), let count = Int(exactly: number.value), count > 0
            else { return nil }
            request.details[field] = .count(count)
        case .name:
            guard let name = Self.reply(tokens) else { return nil }
            request.name = request.action == .make && request.kind == .location ? Self.title(name) : name
        case .location:
            guard let words = Self.reply(tokens) else { return nil }
            Self.put(words, into: &request)
        case .newName, .initials, .text:
            guard let words = Self.reply(tokens) else { return nil }
            request.details[field] = .words(words)
        }
        return request
    }

    /// "No, 25 mg/mL", "make that box B" and "no, yesterday", while something is read back. A
    /// location counts only if one was said before, so stray words cannot add one.
    func correct(_ request: ThingRequest, with transcript: String) -> ThingRequest? {
        let refusals: Set = ["no", "nope", "nah", "sorry", "wait", "actually", "oops", "whoops"]
        let tokens = Array(Utterance(transcript).trimmed.drop { refusals.contains($0.word) })
        var request = request
        if let detail = concentration(tokens, in: request), request.details[.concentration] != nil {
            request.details[.concentration] = detail
        } else if let (day, _) = days.read(tokens), request.action == .make || request.details[.madeOn] != nil || request.details[.thaws] != nil
            || request.kind == .kit && request.action == .change
        {
            request.details[.madeOn] = day
        } else if request.details[.location] != nil, let words = Self.reply(tokens),
            Self.isContainer(words) || SpotWords(words) != nil
        {
            Self.put(words, into: &request)
        } else {
            return nil
        }
        return request
    }

    /// "D2" changes only the spot, so the box stays, picked or not. Another box needs a new pick.
    private static func put(_ words: String, into request: inout ThingRequest) {
        var old: String?
        if case .words(let said)? = request.details[.location] { old = said }
        if SpotWords(words)?.place != nil || SpotWords(words) == nil { request.picked[.location] = nil }
        request.details[.location] = .words(SpotWords.joining(old, words))
    }

    private func concentration(_ tokens: [Token], in request: ThingRequest) -> ThingRequest.Detail? {
        let isVolume = PercentWords.isVolume(tokens.map(\.word))
        // The question was whether ten percent is by weight or by volume.
        if case .percent(let number)? = request.details[.concentration], let isVolume {
            return (try? LabelConcentration(number, isVolume ? .percentVolumeVolume : .percentWeightVolume))
                .map { .concentration($0) }
        }
        let values = scanner.elements(tokens).filter { $0.measurement != nil }
        guard values.count == 1 else { return nil }
        return switch LabelReader.read(values[0], isVolume: isVolume) {
        case .label(let label): .concentration(label)
        case .percent(let number): .percent(number)
        case .none: nil
        }
    }

    /// "None", "it doesn't have one" and "no concentration", for media and ethanol.
    private static func saysNone(_ tokens: [Token]) -> Bool {
        let words = tokens.map(\.word).filter { !["there", "there's", "it", "it's", "has", "is", "the", "label", "on", "a", "any", "says"].contains($0) }
        return [
            ["none"], ["nothing"], ["no", "concentration"], ["without"], ["without", "concentration"], ["isn't", "one"], ["doesn't", "have", "one"],
            ["does", "not", "have", "one"], ["no", "number"],
        ].contains(words)
    }

    /// "It's in the door", without the words around it.
    private static func reply(_ tokens: [Token]) -> String? {
        let lead: Set = ["it's", "its", "it", "is", "in", "the", "a", "an", "my", "call", "called", "to", "on", "to"]
        var words = tokens[...]
        while let first = words.first, words.count > 1, lead.contains(first.word) { words = words.dropFirst() }
        return words.isEmpty ? nil : words.map(\.text).joined(separator: " ")
    }

    private static let positions = ["first": 0, "one": 0, "second": 1, "two": 1, "third": 2, "three": 2, "fourth": 3, "four": 3]

    /// "The second one", "number two", or words that fit exactly one of them.
    static func pick(_ tokens: [Token], from choices: [ThingRequest.Choice]) -> ThingRequest.Choice? {
        let ignored: Set = ["the", "one", "number", "in", "on", "a", "it's", "that", "please", "with", "from", "made"]
        let words = tokens.map(\.word).filter { !ignored.contains($0) }
        if words.count <= 1 {
            // "One" is a position only if nothing else was said: "the second one" is the second.
            let said = words.first ?? (tokens.contains { $0.word == "one" } ? "one" : "")
            let position = positions[said] ?? Int(said).map { $0 - 1 }
            if said == "last" { return choices.last }
            if let position, choices.indices.contains(position) { return choices[position] }
        }
        guard !words.isEmpty else { return nil }
        // "Fifty" is how people say it and "50" is how the label has it.
        let digits = words.enumerated().map { index, word in
            NumberReader.read(tokens.filter { $0.word == word }, at: 0).map { number in
                number.value == number.value.rounded() ? String(Int(number.value)) : String(number.value)
            } ?? words[index]
        }
        let fits = choices.filter { choice in
            let label = Set(Tokenizer.tokens(in: "\(choice.label) \(choice.spoken ?? "")").map(\.word))
            return digits.allSatisfy(label.contains)
        }
        return fits.count == 1 ? fits[0] : nil
    }
}
