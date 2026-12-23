import Foundation
import Observation

/// One line, read once. It holds the words that were heard and never the sound.
struct LineReading: Codable, Hashable, Sendable {
    enum Place: String, Codable, CaseIterable, Identifiable, Sendable {
        case quiet, noisy
        var id: Self { self }
    }

    let line: String
    let place: Place
    /// One list for each recognizer, best first.
    let heard: [[String]]
}

/// What was heard for the lines somebody read aloud. It stays on this phone: a backup leaves it out,
/// and it goes when the account is deleted.
@MainActor @Observable final class ReadingBook {
    static let key = "voice.readings"

    private(set) var readings: [LineReading]
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        readings = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode([LineReading].self, from: $0) } ?? []
    }

    func reading(of line: String, in place: LineReading.Place) -> LineReading? {
        readings.first { $0.line == line && $0.place == place }
    }

    /// Reading a line again replaces the first try.
    func keep(_ reading: LineReading) {
        readings.removeAll { $0.line == reading.line && $0.place == reading.place }
        readings.append(reading)
        if let data = try? JSONEncoder().encode(readings) { defaults.set(data, forKey: Self.key) }
    }

    func forgetAll() {
        readings = []
        defaults.removeObject(forKey: Self.key)
    }

    /// Worked out afresh each time, so an update that hears better shows it without reading again.
    func score(in place: LineReading.Place, by parser: IntentParser, names: [String] = []) -> ReadingScore {
        ReadingScore(readings.filter { $0.place == place }.map { parser.check($0.line, heard: $0.heard, names: names) })
    }
}

struct ReadingScore: Equatable, Sendable {
    private let counts: [LineResult: Int]

    init(_ results: [LineResult]) { counts = results.reduce(into: [:]) { $0[$1, default: 0] += 1 } }

    subscript(_ result: LineResult) -> Int { counts[result] ?? 0 }
    var total: Int { counts.values.reduce(0, +) }
}
