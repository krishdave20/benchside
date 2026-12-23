import Foundation
import Observation

/// What a tapped notification is about, read from its name.
enum AlertTap: Hashable, Sendable {
    case timer(TimerRun.ID)
    case reminder
    case thaw

    /// The names are given out in `TimerText`, `ReminderNotification` and `ThawNotification`. Those that
    /// are waiting on a phone already have them, so they can't change.
    init?(notification name: String) {
        let parts = name.split(separator: ".")
        switch parts.first {
        case "timer":
            guard parts.count > 1, let id = UUID(uuidString: String(parts[1])) else { return nil }
            self = .timer(id)
        case "reminder": self = .reminder
        case "thaw": self = .thaw
        default: return nil
        }
    }
}

/// Holds a tapped notification until the screen it leads to can open. The tap may be what started the app.
@MainActor @Observable final class AlertDoor {
    /// For `RootView`.
    var tapped: AlertTap?
    /// A tab somebody asked for by voice. For `RootView`.
    var page: Page?
    /// For `BenchScreen`, once its tab is in front.
    var onBench: AlertTap?
}
