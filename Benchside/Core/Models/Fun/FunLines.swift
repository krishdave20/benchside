import Foundation

/// Lab weather, which is made up. One line a day, so it does not change while someone reads it.
enum LabWeather {
    static let count = 10

    /// From 1 to `count`. Every line comes up once before any comes back.
    static func line(on date: Date, calendar: Calendar = .current) -> Int {
        // Three shares no factor with ten, so the steps reach every line, and out of order.
        dayNumber(date, calendar) * 3 % count + 1
    }

    static func dayNumber(_ date: Date, _ calendar: Calendar) -> Int {
        let start = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0))
        return max(0, calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0)
    }
}

/// Three parts put together: who, what it did, and why. Nothing keeps them.
struct Excuse: Hashable, Sendable {
    static let count = 7
    let who: Int
    let did: Int
    let why: Int

    /// Never the same one twice in a row.
    static func new(after last: Excuse?, using random: inout some RandomNumberGenerator) -> Excuse {
        while true {
            let next = Excuse(
                who: .random(in: 1...count, using: &random), did: .random(in: 1...count, using: &random),
                why: .random(in: 1...count, using: &random))
            if next != last { return next }
        }
    }
}

/// What the diary is written from: one day, counted from the record.
struct DiaryDay: Hashable, Sendable {
    /// The order decides which one wins when there was as much of two.
    enum Kind: String, CaseIterable, Sendable { case steps, calculations, timers, notes }

    static let lines = 2
    let day: Date
    private(set) var counts: [Kind: Int] = [:]

    init(_ entries: [LogEntry], on day: Date, calendar: Calendar = .current) {
        self.day = calendar.startOfDay(for: day)
        for entry in entries where calendar.isDate(entry.at, inSameDayAs: day) {
            if let kind = Kind(entry.content) { counts[kind, default: 0] += 1 }
        }
    }

    /// What there was most of. Nil on a day with nothing written down.
    var most: (kind: Kind, count: Int)? {
        guard let top = counts.values.max(), let kind = Kind.allCases.first(where: { counts[$0] == top }) else { return nil }
        return (kind, top)
    }

    /// Which of the lines for that kind, from 1.
    func line(calendar: Calendar = .current) -> Int { LabWeather.dayNumber(day, calendar) % Self.lines + 1 }
}

private extension DiaryDay.Kind {
    /// Nil for things the diary does not count, such as a timer being started or a skipped step.
    init?(_ content: LogEntry.Content) {
        switch content {
        case .note: self = .notes
        case .calculation: self = .calculations
        case .timer(let event):
            guard case .finished = event.kind else { return nil }
            self = .timers
        case .step(let event):
            guard case .done = event.step.outcome else { return nil }
            self = .steps
        case .reading: return nil
        }
    }
}
