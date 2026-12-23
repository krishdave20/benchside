import Foundation

/// Writes a session as plain sentences. Every number, unit and name comes from the saved entries, and
/// whatever was not recorded is marked instead of guessed.
struct MethodsWriter {
    private static let sentencesInParagraph = 5
    private let calculations = CalculationText()
    private let timers = TimerText()

    func text(_ session: Session) -> String { Self.text(paragraphs(session)) }

    static func text(_ paragraphs: [[DraftSentence]]) -> String {
        paragraphs.map { $0.map(\.text).joined(separator: " ") }.joined(separator: "\n\n")
    }

    func paragraphs(_ session: Session) -> [[DraftSentence]] {
        var result = [[span(session)]]
        // Steps of one protocol belong together.
        var run: ProtocolRun.ID?
        for entry in session.entries {
            if case .step(let event) = entry.content, event.run != run {
                run = event.run
                result.append([sentence("followed", event.protocolName)])
                let bottles = session.runBottles(of: event.run).map { UsedBottleText().line($0) }
                if !bottles.isEmpty { result[result.count - 1].append(sentence("used", bottles.joined(separator: "; "))) }
            }
            let sentences = sentences(entry, in: session)
            guard !sentences.isEmpty else { continue }
            if result.count == 1 || (result.last?.count ?? 0) >= Self.sentencesInParagraph { result.append([]) }
            result[result.count - 1] += sentences
        }
        if result.count == 1 { result.append([DraftSentence(pieces: [.fact(gap("nothing"))])]) }
        return result
    }

    // MARK: Sentences

    private func span(_ session: Session) -> DraftSentence {
        func moment(_ date: Date) -> String { date.formatted(date: .long, time: .shortened) }
        return sentence("span", moment(session.startedAt), session.endedAt.map(moment) ?? gap("end"))
    }

    private func sentences(_ entry: LogEntry, in session: Session) -> [DraftSentence] {
        switch entry.content {
        case .note(let note):
            // Questions, plans and ideas are not something that was done.
            guard note.tags.isDisjoint(with: [.question, .toDo, .idea, .dump]) else { return [] }
            return [sentence("note", "\"\(note.text)\"")]
        case .reading(let value):
            return [sentence("reading", value.label, screen(value.value) + estimate(value.isEstimate))]
        case .calculation(let made): return calculation(made)
        case .timer(let event): return timer(event, in: session)
        case .step(let event): return step(event.step)
        }
    }

    private func calculation(_ made: LoggedCalculation) -> [DraftSentence] {
        func list(_ items: [RecordedItem], _ precision: QuantityText.Precision) -> String {
            items.map { item in
                let value = calculations.quantities.screen(item.value, field: item.field, precision: precision)
                return "\(calculations.label(item, reagent: made.reagent)) \(value)\(estimate(item.isEstimate))"
            }.joined(separator: "; ")
        }
        let title = calculations.title(made.record.kind, reagent: made.reagent)
        // A plate or a count was filled or counted, not worked out from anything.
        if [.plateMap, .count].contains(made.record.kind) {
            let name = made.record.inputs.compactMap { if case .text(let name) = $0.value { name } else { nil } }.first
            return [sentence("counted", name.map { "\(title), \"\($0)\"" } ?? title, list(made.record.results, .result))]
        }
        var result = [sentence("calculation", title, list(made.record.inputs, .input))]
        if !made.record.results.isEmpty { result.append(sentence("result", list(made.record.results, .result))) }
        // Without a reagent there may be no bottle to name, as for a cell count.
        if made.reagent != nil { result.append(sentence("bottle", made.bottle?.name ?? gap("bottle"))) }
        return result
    }

    private func timer(_ event: TimerEvent, in session: Session) -> [DraftSentence] {
        let name = event.name ?? gap("name")
        switch event.kind {
        case .finished: return []
        case .stopped: return [sentence("timer.stopped", name)]
        case .started(let program):
            var isStep = false
            var hasEnd = false
            for entry in session.entries {
                switch entry.content {
                // The step says the same settings, so its timer would only repeat them.
                case .step(let step): isStep = isStep || (step.step.step.name == event.name && step.step.step.timer == program)
                case .timer(let other) where other.timer == event.timer:
                    if case .started = other.kind {} else { hasEnd = true }
                default: break
                }
            }
            let started = isStep ? [] : [sentence("timer", name, words(program))]
            return started + (hasEnd ? [] : [sentence("timer.end", name, gap("end"))])
        }
    }

    private func step(_ step: RunStep) -> [DraftSentence] {
        let name = "\"\(step.step.name)\""
        switch step.outcome {
        case .pending: return []
        case .done:
            let settings = settings(step.step)
            return [sentence("done", name)] + (settings.map { [sentence("settings", $0)] } ?? [])
        case .skipped(let reason, _): return [sentence("skipped", name), sentence("reason", reason ?? gap("reason"))]
        case .stopped(let reason, _): return [sentence("stopped", name), sentence("reason", reason ?? gap("reason"))]
        }
    }

    // MARK: Values

    /// What the step was set to. A temperature or a speed with no time next to it is a gap, and so is a
    /// time with neither. Nil if the step had no settings at all.
    private func settings(_ step: ProtocolStep) -> String? {
        let speed = step.speed.map { screen($0.quantity.recorded) }
        let hasConditions = step.temperature != nil || speed != nil
            || step.timer?.stages.contains { $0.steps.contains { $0.temperature != nil } } == true
        guard hasConditions || step.timer != nil else { return nil }
        let parts = [
            step.temperature.map { screen(.temperature($0)) } ?? (hasConditions ? nil : gap("temperature")),
            speed, step.timer.map(words) ?? gap("time"),
        ]
        return parts.compactMap(\.self).joined(separator: ", ")
    }

    /// "10 min", or every part of a program: "35 cycles of (anneal 58 °C 30 s)".
    func words(_ program: TimerProgram) -> String {
        if let time = program.singleTime { return screen(.time(time)) }
        return program.stages.map { stage in
            let steps = stage.steps.map { step in
                [step.name, step.temperature.map { screen(.temperature($0)) },
                 step.duration.map { screen(.time($0)) } ?? Copy.text("week.methods.hold")]
                    .compactMap(\.self).joined(separator: " ")
            }.joined(separator: ", ")
            return stage.repeats > 1 ? Copy.text("week.methods.cycles", String(stage.repeats), steps) : steps
        }.joined(separator: "; ")
    }

    private func screen(_ value: RecordedValue) -> String { calculations.quantities.screen(value, field: .volume) }
    private func estimate(_ isEstimate: Bool) -> String { isEstimate ? " (\(Copy.text("week.methods.estimate")))" : "" }
    private func gap(_ key: String) -> String { "[\(Copy.text("week.gapmark.\(key)"))]" }

    /// Fills a line from the string file, and remembers which parts were filled in. No line takes more
    /// than two.
    private func sentence(_ key: String, _ facts: String...) -> DraftSentence {
        // A character no one can type stands for each fact, so the line can be taken apart again.
        let mark: Character = "\u{1}"
        func hole(_ number: Int) -> String { "\(mark)\(number)\(mark)" }
        let line = Copy.text("week.methods.\(key)", hole(0), hole(1))
        var pieces: [DraftSentence.Piece] = []
        for (index, part) in line.split(separator: mark, omittingEmptySubsequences: false).enumerated() {
            // Every other part is the number of a fact.
            if index % 2 == 1, let number = Int(part), facts.indices.contains(number) {
                pieces.append(.fact(facts[number]))
                continue
            }
            var words = part
            // Somebody's own words may bring their full stop along, and a sentence needs only one.
            if words.first == ".", case .fact(let fact) = pieces.last, Self.endsSentence(fact) { words.removeFirst() }
            if !words.isEmpty { pieces.append(.words(String(words))) }
        }
        return DraftSentence(pieces: pieces)
    }

    private static func endsSentence(_ fact: String) -> Bool {
        fact.last { !"\"\u{201D}'\u{2019})".contains($0) }.map { ".!?\u{2026}".contains($0) } ?? false
    }
}
