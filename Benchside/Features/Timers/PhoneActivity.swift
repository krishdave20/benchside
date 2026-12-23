import Foundation

@MainActor enum LivePort {
    static func make() -> any LiveShowing {
        #if canImport(ActivityKit) && !targetEnvironment(macCatalyst)
        PhoneActivity()
        #else
        NoActivity()
        #endif
    }
}

#if canImport(ActivityKit) && !targetEnvironment(macCatalyst)
import ActivityKit

/// The one Live Activity for all timers. No push updates, which would need a server.
@MainActor final class PhoneActivity: LiveShowing {
    private typealias Timers = Activity<TimerActivityAttributes>
    /// One from before the app was closed is still on the Lock Screen, and is used again.
    private var current: Timers? = Timers.activities.first { $0.activityState == .active || $0.activityState == .stale }

    var isAllowed: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    var status: LiveStatus {
        guard let current else { return .none }
        let since = current.attributes.startedAt
        // Past the limit iOS has ended it, which is not the same as somebody swiping it away.
        guard since.addingTimeInterval(LiveTimer.systemLimit) > .now else { return .none }
        return switch current.activityState {
        case .active, .stale: .shown(since: since)
        case .dismissed: .putAway
        default: .none
        }
    }

    func start(_ state: TimerActivityState, staleAt: Date?, now: Date) async {
        let old = Timers.activities
        // Refused if too many apps show something, or the app just left the screen. The old one then
        // stays, and the next change tries again.
        guard let new = try? Timers.request(
            attributes: .init(startedAt: now), content: .init(state: state, staleDate: staleAt), pushType: nil)
        else { return }
        current = new
        for activity in old { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    func update(_ state: TimerActivityState, staleAt: Date?) async {
        let id = current?.id
        for activity in Timers.activities where activity.id == id {
            await activity.update(.init(state: state, staleDate: staleAt))
        }
    }

    func end() async {
        for activity in Timers.activities { await activity.end(nil, dismissalPolicy: .immediate) }
        current = nil
    }
}
#endif
