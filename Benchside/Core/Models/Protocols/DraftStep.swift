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

/// One timer of a step, or a question about one.
struct TimerSlot: Identifiable, Hashable, Sendable {
    let id: UUID
    var reading: Reading<StepWait>

    init(_ reading: Reading<StepWait>) {
        id = UUID()
        self.reading = reading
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
    /// The step's timers, in the order they are started.
    var timers: [TimerSlot] = []
    var temperature = Reading<Temperature>.none
    var speed = Reading<SpinSpeed>.none
    /// Set once the person changes what to get ready.
    var ready: [Preparation]?

    /// `follows` is the list marker that came before the text, if there was one.
    init(_ text: String, follows marker: Character? = nil) {
        id = UUID()
        name = text
        timers = StepReader.waits(in: text).map(TimerSlot.init)
        temperature = StepReader.temperature(in: text, follows: marker)
        speed = StepReader.speed(in: text)
    }

    var isUnclear: Bool { timers.contains(where: \.reading.isUnclear) || temperature.isUnclear || speed.isUnclear }

    /// Times in the lines under the step. They are offered and never set by themselves, since a note
    /// may be about something else.
    var notedWaits: [StepWait] {
        let options = notes.split(separator: "\n").flatMap { StepReader.waits(in: String($0)) }.flatMap { reading in
            switch reading {
            case .none: [StepWait]()
            case .read(let wait): [wait]
            case .unclear(let waits): waits
            }
        }
        let used = timers.compactMap(\.reading.value)
        return options.reduce(into: []) { if !$0.contains($1), !used.contains($1), $0.count < 4 { $0.append($1) } }
    }

    /// True if any number was found, clear or not.
    var hasNumbers: Bool { !timers.isEmpty || temperature != .none || speed != .none }

    var step: ProtocolStep {
        ProtocolStep(
            id: id, name: name.trimmed, notes: notes, timer: .waits(timers.compactMap(\.reading.value)),
            temperature: temperature.value, speed: speed.value, ready: ready)
    }
}
