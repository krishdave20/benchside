import Foundation
import Observation

/// Runs the timers: every change is saved, and the alerts are planned again to match.
@MainActor @Observable final class TimerBoard {
    /// The most serious problem with the alerts, if there is one.
    enum Notice: Hashable {
        case notificationsOff
        case timersWithoutAlert(Int)
        case alertsFailed(Int)
        case alertsLeftOut(Int)
    }

    enum StorageNotice: Hashable {
        case notSaved
        case unreadable(Int)
    }

    private(set) var timers = TimerSet()
    private(set) var notice: Notice?
    private(set) var storageNotice: StorageNotice?

    private let alerts: any AlertScheduling
    /// Nil if the database could not be opened. Timers still run, but are not saved.
    private let store: (any TimerStoring)?
    /// Places left free for other notifications, out of the few that iOS allows.
    private let reserved: Int
    private let now: () -> Date
    private let text = TimerText()

    @ObservationIgnored private var planning: Task<Void, Never>?
    @ObservationIgnored private var planIsStale = false
    @ObservationIgnored private var mayAsk = false

    init(alerts: any AlertScheduling, store: (any TimerStoring)?, reserved: Int = 0, now: @escaping () -> Date = { .now }) {
        self.alerts = alerts
        self.store = store
        self.reserved = reserved
        self.now = now
        do {
            guard let saved = try store?.load() else { storageNotice = .notSaved; return }
            timers = TimerSet(runs: saved.runs)
            if saved.unreadable > 0 { storageNotice = .unreadable(saved.unreadable) }
        } catch {
            storageNotice = .notSaved
        }
    }

    // MARK: Changes

    @discardableResult func start(name: String?, duration: TimeSpan) throws -> TimerRun.ID {
        start(try TimerRun(name: name, duration: duration, start: now()))
    }

    @discardableResult func start(name: String?, program: TimerProgram) throws -> TimerRun.ID {
        start(try TimerRun(name: name, program: program, start: now()))
    }

    private func start(_ run: TimerRun) -> TimerRun.ID {
        timers.add(run)
        mayAsk = true
        changed()
        return run.id
    }

    @discardableResult func pause(_ id: TimerRun.ID) -> Bool { change(id) { $0.pause(at: $1) } }
    @discardableResult func resume(_ id: TimerRun.ID) -> Bool { change(id) { $0.resume(at: $1) } }
    @discardableResult func skip(_ id: TimerRun.ID) -> Bool { change(id) { $0.skip(at: $1) } }
    @discardableResult func back(_ id: TimerRun.ID) -> Bool { change(id) { $0.back(at: $1) } }
    @discardableResult func resync(_ id: TimerRun.ID, toCycle cycle: Int) -> Bool {
        change(id) { $0.resync(toCycle: cycle, at: $1) }
    }

    /// Stops a timer, or clears a finished one.
    func remove(_ id: TimerRun.ID) {
        timers.remove(id)
        changed()
    }

    /// Call when the app comes to the front. A long run gets its next alerts, and a change to
    /// the notification setting is noticed.
    func refresh() { plan() }

    /// Waits until the alerts match the timers.
    func settled() async { await planning?.value }

    private func change(_ id: TimerRun.ID, _ change: (inout TimerRun, Date) -> Bool) -> Bool {
        let date = now()
        guard timers.change(id, { change(&$0, date) }) else { return false }
        changed()
        return true
    }

    private func changed() {
        do {
            if let store {
                try store.save(timers.runs)
                storageNotice = nil
            }
        } catch {
            storageNotice = .notSaved
        }
        plan()
    }

    // MARK: Alerts

    /// Scheduling takes a moment, and a timer can change meanwhile. One task does the work and
    /// starts over if its plan went out of date, so an old plan can never land last.
    private func plan() {
        planIsStale = true
        guard planning == nil else { return }
        planning = Task {
            while planIsStale {
                planIsStale = false
                await setAlerts()
            }
            planning = nil
        }
    }

    private func setAlerts() async {
        var permission = await alerts.permission()
        if permission == .notAsked, mayAsk { permission = await alerts.askPermission() }
        mayAsk = false
        guard permission == .allowed else {
            notice = permission == .denied ? .notificationsOff : nil
            return
        }
        let plan = AlertPlan(runs: timers.runs, after: now(), limit: AlertPlan.systemLimit - reserved)
        let requests = plan.scheduled.compactMap { alert in
            timers[alert.timer].map { text.request(for: alert, run: $0) }
        }
        let refused = await alerts.replaceAll(with: requests)
        notice = if plan.finalAlertsLeftOut > 0 {
            .timersWithoutAlert(plan.finalAlertsLeftOut)
        } else if refused > 0 {
            .alertsFailed(refused)
        } else if plan.leftOut > 0 {
            .alertsLeftOut(plan.leftOut)
        } else {
            nil
        }
    }
}
