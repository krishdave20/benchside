import SwiftUI

/// Where the running timers are shown outside the app. `PhoneActivity` is the real one.
@MainActor protocol LiveShowing: AnyObject {
    /// False if the person turned Live Activities off in Settings, or the device has none.
    var isAllowed: Bool { get }
    var status: LiveStatus { get }
    /// Shows it anew, in place of any that is there. Only works while the app is open.
    func start(_ state: TimerActivityState, staleAt: Date?, now: Date) async
    func update(_ state: TimerActivityState, staleAt: Date?) async
    func end() async
}

enum LiveStatus: Hashable, Sendable {
    case none
    case shown(since: Date)
    /// Somebody swiped it off the Lock Screen.
    case putAway
}

/// Keeps the Lock Screen and the Dynamic Island in step with the timers. It is only a display: the
/// notifications do the alerting, whether or not this is there.
@MainActor final class LiveTimerBoard {
    private let port: any LiveShowing
    private let now: () -> Date
    private let text = LiveTimerText()
    private var runs: [TimerRun] = []
    private var last: TimerActivityState?
    /// The timers there were when it was swiped away. Another one brings it back.
    private var putAway: Set<TimerRun.ID>?
    private var work: Task<Void, Never>?
    private var isStale = false

    init(port: any LiveShowing, now: @escaping () -> Date = { .now }) {
        self.port = port
        self.now = now
    }

    /// One task does the work and starts over if the timers changed meanwhile, so an old picture never
    /// lands last.
    func show(_ runs: [TimerRun]) async {
        self.runs = runs
        isStale = true
        if work == nil {
            work = Task {
                while isStale {
                    isStale = false
                    await showNow()
                }
                work = nil
            }
        }
        await work?.value
    }

    /// When a listed step begins or a countdown ends, which is when the picture could say more.
    func nextChange() -> Date? {
        let date = now()
        return (last?.rows ?? []).flatMap { $0.coming.map(\.at) + [$0.until].compactMap(\.self) }.filter { $0 > date }.min()
    }

    private func showNow() async {
        guard port.isAllowed else { last = nil; return }
        let date = now()
        guard let state = text.state(for: runs, at: date) else {
            (last, putAway) = (nil, nil)
            if port.status != .none { await port.end() }
            return
        }
        let staleAt = state.staleAt
        switch port.status {
        case .none: await port.start(state, staleAt: staleAt, now: date)
        case .shown(let since):
            // It would be gone before the last timer ends, or within a few hours, so it gets a new life.
            let need = max(state.rows.compactMap(\.until).max() ?? date, date.addingTimeInterval(LiveTimer.systemLimit / 2))
            if since.addingTimeInterval(LiveTimer.systemLimit) <= need {
                await port.start(state, staleAt: staleAt, now: date)
            } else if state != last {
                await port.update(state, staleAt: staleAt)
            }
        case .putAway:
            let ids = Set(runs.map(\.id))
            let known = putAway ?? ids
            guard ids.isSubset(of: known) else {
                putAway = nil
                await port.start(state, staleAt: staleAt, now: date)
                break
            }
            putAway = known
        }
        last = state
    }
}

private extension TimerActivityState {
    /// iOS draws it once more at this time, and by then the first steps have passed.
    var staleAt: Date? {
        rows.compactMap { $0.coming.isEmpty ? nil : $0.coming.prefix(TimerActivityState.stepsShown(rows: rows.count)).last?.at }.min()
            ?? rows.compactMap(\.until).min()
    }
}

/// For devices and builds without Live Activities.
@MainActor final class NoActivity: LiveShowing {
    var isAllowed: Bool { false }
    var status: LiveStatus { .none }
    func start(_ state: TimerActivityState, staleAt: Date?, now: Date) async {}
    func update(_ state: TimerActivityState, staleAt: Date?) async {}
    func end() async {}
}

extension View {
    func showsTimersOutside(_ live: LiveTimerBoard, board: TimerBoard) -> some View {
        modifier(LiveKeeper(live: live, board: board))
    }
}

private struct LiveKeeper: ViewModifier {
    let live: LiveTimerBoard
    let board: TimerBoard
    @Environment(\.scenePhase) private var phase

    private struct Moment: Hashable {
        let timers: TimerSet
        let isOpen: Bool
    }

    func body(content: Content) -> some View {
        content.task(id: Moment(timers: board.timers, isOpen: phase == .active)) {
            guard phase == .active else { return }
            // While the app is open it can also move the list of steps along.
            while !Task.isCancelled {
                await live.show(board.timers.runs)
                guard let next = live.nextChange() else { return }
                try? await Task.sleep(for: .seconds(max(0, next.timeIntervalSinceNow) + 0.1))
            }
        }
    }
}
