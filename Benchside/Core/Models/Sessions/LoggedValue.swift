import Foundation

/// A value and what it is, such as "anneal temperature" and 58 °C.
///
/// Search uses these, so an answer comes from the exact number and never from a sentence. The
/// label is for matching. The screen shows a calculation with its own wording.
struct LoggedValue: Hashable, Codable, Sendable {
    let label: String
    let value: RecordedValue
    let isEstimate: Bool

    init(_ label: String, _ value: RecordedValue, isEstimate: Bool = false) {
        self.label = label
        self.value = value
        self.isEstimate = isEstimate
    }
}

extension LogEntry.Content {
    /// Every value in the entry. They are worked out from what was saved, so the two can never
    /// disagree.
    var values: [LoggedValue] {
        switch self {
        case .note: []
        case .reading(let value): [value]
        case .calculation(let calculation):
            (calculation.record.inputs + calculation.record.results).map { item in
                // "amp stock concentration". Without the reagent a search for it finds nothing.
                let words = [item.name ?? calculation.reagent, item.field.words].compactMap { $0?.nilIfBlank }
                return LoggedValue(words.joined(separator: " "), item.value, isEstimate: item.isEstimate)
            }
        case .timer(let event):
            if case .started(let program) = event.kind { program.values(name: event.name) } else { [] }
        case .step(let event): event.step.step.timer?.values(name: event.step.step.name) ?? []
        }
    }
}

extension Field {
    /// "finalVolume" as "final volume".
    var words: String {
        rawValue.reduce(into: "") { words, letter in
            if letter.isUppercase { words += " " }
            words += letter.lowercased()
        }
    }
}

private extension TimerProgram {
    func values(name: String?) -> [LoggedValue] {
        stages.flatMap { stage in
            stage.steps.flatMap { step in
                let name = step.name ?? name
                func label(_ kind: String) -> String { [name, kind].compactMap(\.self).joined(separator: " ") }
                return [
                    step.temperature.map { LoggedValue(label("temperature"), .temperature($0)) },
                    step.duration.map { LoggedValue(label("time"), .time($0)) },
                ].compactMap(\.self)
            } + (stage.repeats > 1 ? [LoggedValue("cycles", .count(stage.repeats))] : [])
        }
    }
}
