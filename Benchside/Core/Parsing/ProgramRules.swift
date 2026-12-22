/// PCR programs: "ninety-five for fifteen seconds, sixty for thirty, thirty-five cycles".
struct ProgramRules: Sendable {
    private struct Step {
        var temperature: Temperature
        /// Nil for a hold.
        var duration: TimeSpan?
        var isInitial: Bool
        var isFinal: Bool
        var name: String?

        var step: TimerProgram.Step { .init(name: name, temperature: temperature, duration: duration) }
    }

    private struct Draft {
        var steps: [Step] = []
        /// The number of cycles, how many steps came before it, and whether "of" came after it.
        var cycles: (count: Int, position: Int, saysOf: Bool)?
        var issues: [ParseIssue] = []
        var lastUnit: TimeSpan.Unit?
        var unusedWords: [String] = []
    }

    private static let questions: Set = ["how", "what", "what's", "is", "was", "why", "when", "that", "i", "we", "the", "dilute"]
    private static let knownWords: Set = [
        "for", "at", "then", "and", "with", "by", "followed", "of", "a", "the", "start", "run", "set", "begin",
        "pcr", "program", "thermocycler", "cycler", "repeat", "repeated", "step", "hold", "forever", "infinity",
        "indefinitely", "initial", "final", "first", "last", "denature", "denaturation", "denaturing", "anneal",
        "annealing", "extend", "extension", "extending", "to", "timer", "my", "cycle", "cycles", "up", "on",
    ]
    private static let names = [
        "denature": "denature", "denaturation": "denature", "denaturing": "denature", "anneal": "anneal",
        "annealing": "anneal", "extend": "extend", "extension": "extend", "extending": "extend",
    ]

    func parse(_ utterance: Utterance, _ elements: [Element]) -> Utterance.Result? {
        guard let first = utterance.words.first, !Self.questions.contains(first) else { return nil }
        var draft = read(elements)
        let timed = draft.steps.filter { $0.duration != nil }
        guard timed.count >= 2 || timed.count == 1 && draft.cycles != nil else { return nil }

        for step in draft.steps where !(0...100).contains(step.temperature.value(in: .celsius)) {
            draft.issues.append(.implausibleTemperature(step.temperature))
        }
        if draft.cycles == nil { draft.issues.append(.missingCycles) }
        if !draft.unusedWords.isEmpty { draft.issues.append(.unknownWords(draft.unusedWords)) }
        let program = stages(&draft)
        return (.startTimer(program), draft.issues)
    }

    private func read(_ elements: [Element]) -> Draft {
        var draft = Draft()
        var words: [String] = []
        var index = 0
        while index < elements.count {
            let element = elements[index]
            index += 1
            if element.isWord {
                words.append(element.text)
                if !Self.knownWords.contains(element.text) { draft.unusedWords.append(element.text) }
                continue
            }
            if let colloquial = element.colloquial { draft.issues.append(.assumedNumber(colloquial)) }
            if let count = cycles(element) {
                if draft.cycles == nil {
                    let saysOf = index < elements.count && elements[index].text == "of"
                    draft.cycles = (count, draft.steps.count, saysOf)
                } else {
                    draft.issues.append(.unusedNumber(element.text))
                }
                words = []
                continue
            }
            guard let temperature = temperature(element) else {
                draft.issues.append(.unusedNumber(element.text))
                continue
            }
            let hasFor = index < elements.count && elements[index].text == "for"
            let next = index + (hasFor ? 1 : 0)
            let following = next < elements.count ? elements[next] : nil
            var step = Step(
                temperature: temperature, isInitial: words.contains { ["initial", "first"].contains($0) },
                isFinal: words.contains { ["final", "last"].contains($0) },
                name: words.compactMap { Self.names[$0] }.last)
            if case .duration(let span, let unit)? = following?.kind {
                step.duration = span
                draft.lastUnit = unit
                index = next + 1
            } else if hasFor || element.measurement != nil, let number = following?.number, !words.contains("hold") {
                // "Sixty for thirty" takes the unit of the step before it.
                let span = TimeSpan(number, draft.lastUnit ?? .seconds)
                draft.issues.append(
                    draft.lastUnit == nil ? .missingUnit(number) : .assumedUnit(spoken: elements[next].text, .time(span)))
                step.duration = span
                index = next + 1
            } else {
                let forever: Set = ["hold", "forever", "infinity", "indefinitely"]
                guard words.contains("hold") || following.map({ forever.contains($0.text) }) ?? false else {
                    draft.issues.append(.unusedNumber(element.text))
                    continue
                }
            }
            draft.steps.append(step)
            words = []
        }
        return draft
    }

    private func cycles(_ element: Element) -> Int? {
        switch element.kind {
        case .count(let count, .cycles), .count(let count, .times):
            count > 0 ? Int(exactly: count) : nil
        case .measurement(let measurement):
            if case .foldConcentration? = measurement.candidates.first, measurement.number > 0 {
                Int(exactly: measurement.number)
            } else {
                nil
            }
        default: nil
        }
    }

    private func temperature(_ element: Element) -> Temperature? {
        if let number = element.number { return Temperature(number, .celsius) }
        if case .temperature(let temperature)? = element.measurement?.candidates.first { return temperature }
        return nil
    }

    /// Sorts steps into before, during and after the cycles.
    private func stages(_ draft: inout Draft) -> TimerProgram {
        guard let cycles = draft.cycles else {
            return TimerProgram(stages: [.init(steps: draft.steps.map(\.step), repeats: 1)])
        }
        let steps = draft.steps
        let later = steps[cycles.position...].filter { !$0.isFinal && $0.duration != nil }.count
        let countCameFirst = later > 0 && (cycles.saysOf || later > cycles.position)
        if countCameFirst, !steps[..<cycles.position].allSatisfy(\.isInitial) {
            draft.issues.append(.assumedStage)
        }
        var before: [Step] = countCameFirst ? Array(steps[..<cycles.position]) : []
        var during = Array(countCameFirst ? steps[cycles.position...] : steps[..<cycles.position])
        var after: [Step] = countCameFirst ? [] : Array(steps[cycles.position...])

        while let first = during.first, first.isInitial, during.count > 1 {
            before.append(during.removeFirst())
        }
        while let last = during.last, last.duration == nil || last.isFinal, during.count > 1 {
            after.insert(during.removeLast(), at: 0)
        }
        // The same temperature twice in a row means that one of the two is outside the cycles.
        if during.count > 2, during[0].temperature == during[1].temperature {
            before.append(during.removeFirst())
            draft.issues.append(.assumedStage)
        }
        if during.count > 2, during[during.count - 1].temperature == during[during.count - 2].temperature {
            after.insert(during.removeLast(), at: 0)
            draft.issues.append(.assumedStage)
        }
        func single(_ steps: [Step]) -> [TimerProgram.Stage] { steps.map { .init(steps: [$0.step], repeats: 1) } }
        return TimerProgram(
            stages: single(before) + [.init(steps: during.map(\.step), repeats: cycles.count)] + single(after))
    }
}
