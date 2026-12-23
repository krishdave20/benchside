import Foundation

/// What the app made of one kind of number in a line of text.
enum Reading<Value: Hashable & Sendable>: Hashable, Sendable {
    case none
    case read(Value)
    /// There is something here that could be read more than one way. The person picks, from
    /// what it might mean or by leaving it out.
    case unclear([Value])

    var value: Value? {
        if case .read(let value) = self { value } else { nil }
    }

    var isUnclear: Bool {
        if case .unclear = self { true } else { false }
    }
}

/// One line of pasted text, before it is a step. The name keeps the whole line as written, so
/// a number that was not read is still there to see.
struct DraftStep: Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var notes = ""
    /// The number this had in the original, such as "3" or "3b", if it had one.
    var label: String?
    var time = Reading<TimeSpan>.none
    var temperature = Reading<Temperature>.none
    var speed = Reading<SpinSpeed>.none

    /// `follows` is the list marker that came before the text, if there was one.
    init(_ text: String, follows marker: Character? = nil) {
        id = UUID()
        name = text
        time = StepReader.time(in: text)
        temperature = StepReader.temperature(in: text, follows: marker)
        speed = StepReader.speed(in: text)
    }

    var isUnclear: Bool { time.isUnclear || temperature.isUnclear || speed.isUnclear }

    /// True if any number was found, clear or not.
    var hasNumbers: Bool { time != .none || temperature != .none || speed != .none }

    var step: ProtocolStep {
        ProtocolStep(
            id: id, name: name.trimmed, notes: notes, timer: time.value.map { .single($0) },
            temperature: temperature.value, speed: speed.value)
    }
}
