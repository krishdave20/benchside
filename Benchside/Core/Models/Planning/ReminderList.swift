import Foundation

/// Something to be reminded of, once or several times with the same gap.
///
/// Saved as JSON under these names. New properties have to be optional.
struct PlannedReminder: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    var words: String
    /// An exact moment, so a clock change or a flight never moves it or stretches a gap.
    var at: Date
    /// Seconds from one to the next. Nil for a single one.
    var gap: Int?
    var times: Int?

    static let gapRange = 5 * 60...7 * 24 * 60 * 60
    static let timesRange = 2...24

    init(id: UUID = UUID(), words: String, at: Date, gap: Int? = nil, times: Int? = nil) {
        self.id = id
        self.words = words
        self.at = at
        self.gap = gap
        self.times = times
    }

    /// Every moment, first to last. Out of range values, as from a damaged file, are pulled back in.
    var moments: [Date] {
        guard let gap, let times else { return [at] }
        let step = min(max(gap, Self.gapRange.lowerBound), Self.gapRange.upperBound)
        let count = min(max(times, Self.timesRange.lowerBound), Self.timesRange.upperBound)
        return (0..<count).map { at.addingTimeInterval(Double($0 * step)) }
    }

    func next(after date: Date) -> Date? { moments.first { $0 > date } }
    var last: Date { moments.last ?? at }
}

struct ReminderList: Hashable, Codable, Sendable {
    /// One notification.
    struct Alert: Hashable, Sendable {
        let reminder: PlannedReminder.ID
        let words: String
        let at: Date
        /// Counts from 1. Always 1 of 1 for a single one.
        let number: Int
        let count: Int
    }

    /// iOS keeps 64 notifications per app. With these and one for thawing, 48 are left for timers,
    /// which is what the most staggered samples need.
    static let mostAlerts = 15
    /// One that is over stays on the page for a day, in case nobody heard it.
    static let keptFor: TimeInterval = 24 * 60 * 60

    private(set) var items: [PlannedReminder] = []

    /// Adds it, or replaces the one with its ID. False if it has no words.
    @discardableResult mutating func put(_ item: PlannedReminder) -> Bool {
        var item = item
        guard let words = item.words.nilIfBlank else { return false }
        item.words = words
        if let index = items.firstIndex(where: { $0.id == item.id }) { items[index] = item } else { items.append(item) }
        return true
    }

    /// Returns it, for Undo.
    @discardableResult mutating func remove(_ id: PlannedReminder.ID) -> PlannedReminder? {
        items.firstIndex { $0.id == id }.map { items.remove(at: $0) }
    }

    mutating func dropOld(at date: Date) { items.removeAll { $0.last.addingTimeInterval(Self.keptFor) < date } }

    /// Those still to come, the next one first, and then those that are over.
    func inOrder(at date: Date) -> [PlannedReminder] {
        items.sorted { ($0.next(after: date) ?? .distantFuture, $0.last) < ($1.next(after: date) ?? .distantFuture, $1.last) }
    }

    /// All that are still to come, soonest first.
    func alerts(after date: Date) -> [Alert] {
        items.flatMap { item in
            let moments = item.moments
            return moments.enumerated().filter { $0.element > date }.map {
                Alert(reminder: item.id, words: item.words, at: $0.element, number: $0.offset + 1, count: moments.count)
            }
        }
        .sorted { ($0.at, $0.words) < ($1.at, $1.words) }
    }
}
