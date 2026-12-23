import Foundation

/// Protocols worth offering for a day, from what was run before. They are offered and never added.
enum LikelyToday {
    struct Run: Sendable {
        let protocolID: UUID
        let startedAt: Date
    }

    /// Longer ago than this says little about today.
    private static let recent = 60 * 86400.0

    /// Last week's on this weekday first, then the ones used last, then those the person keeps at hand.
    static func find(
        runs: [Run], keptAtHand: [UUID], leavingOut: Set<UUID>, now: Date, most: Int = 3, calendar: Calendar = .current
    ) -> [UUID] {
        let today = calendar.startOfDay(for: now)
        let latest = runs.filter { $0.startedAt < today && now.timeIntervalSince($0.startedAt) < recent }
            .sorted { $0.startedAt > $1.startedAt }
        let weekday = calendar.component(.weekday, from: now)
        let sameDay = latest.filter { calendar.component(.weekday, from: $0.startedAt) == weekday }
        let last = sameDay.first.map { first in sameDay.filter { calendar.isDate($0.startedAt, inSameDayAs: first.startedAt) } } ?? []
        var seen = leavingOut
        return Array(((last + latest).map(\.protocolID) + keptAtHand).filter { seen.insert($0).inserted }.prefix(most))
    }
}
