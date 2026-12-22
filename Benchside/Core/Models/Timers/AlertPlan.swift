import Foundation

/// Which alerts to hand to iOS now. It is made again whenever the app is open or a timer
/// changes, so a long run reaches further each time.
struct AlertPlan: Hashable, Sendable {
    /// iOS keeps at most 64 pending notifications per app.
    static let systemLimit = 64

    /// Soonest first.
    let scheduled: [TimerAlert]
    let leftOutByTimer: [TimerRun.ID: Int]
    /// Above zero only with more running timers than places. Those timers would end in silence.
    let finalAlertsLeftOut: Int

    var leftOut: Int { leftOutByTimer.values.reduce(0, +) }

    /// Final alerts go first, then new steps and cycles, then steps inside a cycle. Within
    /// each group the soonest wins. Pass a lower `limit` to leave room for reminders.
    init(runs: [TimerRun], after date: Date, limit: Int = Self.systemLimit) {
        func rank(_ alert: TimerAlert) -> Int { alert.isFinal ? 0 : alert.isInsideCycle ? 2 : 1 }
        let ranked = runs.flatMap { $0.upcomingAlerts(after: date) }
            .sorted { (rank($0), $0.date) < (rank($1), $1.date) }
        let room = max(0, limit)
        let dropped = ranked.dropFirst(room)
        scheduled = ranked.prefix(room).sorted { $0.date < $1.date }
        leftOutByTimer = dropped.reduce(into: [:]) { $0[$1.timer, default: 0] += 1 }
        finalAlertsLeftOut = dropped.count { $0.isFinal }
    }
}
