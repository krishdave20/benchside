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
    private let defaults: UserDefaults
    private var shown: Shown? { didSet { if shown != oldValue { save() } } }
    private var work: Task<Void, Never>?
    private var isStale = false

    private static let key = "timers.outside"

    /// The last display. It is saved, because iOS forgets one that was swiped away, and the app may have
    /// been closed at the time.
    private struct Shown: Hashable, Codable {
        /// The timers there were. Another one brings the display back.
        var timers: Set<TimerRun.ID>
        var since: Date
        var isPutAway = false
    }

    init(port: any LiveShowing, defaults: UserDefaults = .standard, now: @escaping () -> Date = { .now }) {
        self.port = port
        self.defaults = defaults
        self.now = now
        shown = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Shown.self, from: $0) }
    }

    private func save() {
        if let shown { defaults.set(try? JSONEncoder().encode(shown), forKey: Self.key) } else { defaults.removeObject(forKey: Self.key) }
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
        let date = now()
        guard let state = text.state(for: runs, at: date) else {
            (last, shown) = (nil, nil)
            // Whatever the status is: one that iOS ended by itself can stay on the Lock Screen for hours.
            await port.end()
            return
        }
        // Turned off in Settings, which takes it away too, and that is not the same as a swipe.
        guard port.isAllowed else { (last, shown) = (nil, nil); return }
        let ids = Set(runs.map(\.id))
        let status = port.status
        if let shown, isPutAway(shown, status: status, at: date), ids.isSubset(of: shown.timers) {
            self.shown?.isPutAway = true
        } else if case .shown(let since) = status, !needsNewLife(state, since: since, at: date) {
            if state != last { await port.update(state, staleAt: state.staleAt) }
            shown = Shown(timers: ids, since: since)
        } else {
            await port.start(state, staleAt: state.staleAt, now: date)
            // iOS can refuse, and then there is nothing to swipe away.
            if case .shown(let since) = port.status { shown = Shown(timers: ids, since: since) } else { shown = nil }
        }
        last = state
    }

    /// Before the limit only a swipe takes it away. Past the limit iOS does.
    private func isPutAway(_ shown: Shown, status: LiveStatus, at date: Date) -> Bool {
        switch status {
        case .shown: false
        case .putAway: true
        case .none: shown.isPutAway || shown.since.addingTimeInterval(LiveTimer.systemLimit) > date
        }
    }

    /// It would be gone before the last timer ends, or within a few hours.
    private func needsNewLife(_ state: TimerActivityState, since: Date, at date: Date) -> Bool {
        let need = max(state.rows.compactMap(\.until).max() ?? date, date.addingTimeInterval(LiveTimer.systemLimit / 2))
        return since.addingTimeInterval(LiveTimer.systemLimit) <= need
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
