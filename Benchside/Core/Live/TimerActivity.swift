import Foundation

/// What the Lock Screen and the Dynamic Island show. This file is in both the app and the widget
/// extension, and is the only thing they share.
///
/// iOS draws this once and keeps the drawing until the app sends another, which it can only do while
/// it is open. So everything in here has to stay true without the app: clock times, totals, and dates
/// for the system's own countdown. Never a cycle number, and never which step is on now.
struct TimerActivityState: Codable, Hashable, Sendable {
    struct Moment: Codable, Hashable, Sendable {
        var at: Date
        /// With the clock time in it, so it reads right after the moment too.
        var words: String
    }

    struct Row: Codable, Hashable, Sendable, Identifiable {
        var id: UUID
        var name: String
        var line: String
        /// For the countdown. Nil while it is paused or waiting for someone.
        var from: Date?
        var until: Date?
        /// Shown in place of a countdown.
        var symbol: String?
        var coming: [Moment] = []
    }

    var rows: [Row]
    /// Such as "2 more timers in Erlen".
    var more: String?
    /// Takes the place of the steps once the last one listed has passed.
    var openApp: String

    /// How many steps there is room for under each timer.
    static func stepsShown(rows: Int) -> Int { rows == 1 ? 4 : 1 }
}

// The Mac build is only for running the tests, and has no Lock Screen to draw on.
#if canImport(ActivityKit) && !targetEnvironment(macCatalyst)
import ActivityKit

struct TimerActivityAttributes: ActivityAttributes {
    typealias ContentState = TimerActivityState
    /// iOS ends it eight hours after this.
    var startedAt: Date
}
#endif
