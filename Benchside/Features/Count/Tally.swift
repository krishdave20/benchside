import Foundation

/// A count on the go. It is saved on every tap, so a call or a locked phone loses nothing.
struct Tally: Codable, Hashable, Sendable {
    /// How many taps lie between two long buzzes. This app's own choice.
    static let buzzEvery = 10
    static let savedKey = "tally"

    private(set) var count = 0
    var name = ""
    /// Only a finished count is an answer. A pause in the middle must not be written down as one.
    private(set) var isFinished = false
    var kept = NotebookMark()

    mutating func add() {
        guard !isFinished else { return }
        count += 1
    }

    mutating func undo() {
        guard !isFinished, count > 0 else { return }
        count -= 1
    }

    mutating func finish() { isFinished = count > 0 }
    mutating func goOn() { isFinished = false }

    /// True when going from one number to the next completes a ten. Undo never does.
    static func isTen(from old: Int, to new: Int) -> Bool { new > old && new.isMultiple(of: buzzEvery) }

    var record: CalculationRecord? {
        guard isFinished else { return nil }
        return CalculationRecord(
            kind: .count, inputs: name.nilIfBlank.map { [RecordedItem(.label, .text($0))] } ?? [], formula: "",
            results: [RecordedItem(.counted, .count(count))], warnings: [])
    }

    // MARK: Saving

    /// Anything unreadable is an empty count.
    init(saved: Data?) {
        self = saved.flatMap { try? JSONDecoder().decode(Self.self, from: $0) } ?? Tally()
    }

    init() {}

    var saved: Data? { try? JSONEncoder().encode(self) }
}
