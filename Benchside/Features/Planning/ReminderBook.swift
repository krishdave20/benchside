import Foundation
import Observation

/// Keeps the reminders and their notifications. Touch and voice call the same functions.
@MainActor @Observable final class ReminderBook {
    enum Notice: Hashable {
        case notificationsOff
        /// There are some, but this phone never asked. They came with a backup from another one.
        case notAsked
        case refused
        /// iOS has no room for this many yet. They are set when the app is opened later.
        case later(Int)
    }

    private(set) var list: ReminderList
    private(set) var notice: Notice?
    /// As it was the last time the notifications were set, which happens whenever the app is opened.
    private(set) var permission = AlertPermission.notAsked
    private let alerts: any ReminderAlerting
    private let defaults: UserDefaults
    private let now: () -> Date
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var isStale = false
    private static let key = "reminders.list"

    init(alerts: any ReminderAlerting, defaults: UserDefaults = .standard, now: @escaping () -> Date = { .now }) {
        self.alerts = alerts
        self.defaults = defaults
        self.now = now
        list = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(ReminderList.self, from: $0) } ?? ReminderList()
    }

    /// Every change is saved at once. Returns what `edit` returns.
    @discardableResult private func change<Result>(_ edit: (inout ReminderList) -> Result) -> Result {
        var new = list
        let result = edit(&new)
        if new != list {
            list = new
            defaults.set(try? JSONEncoder().encode(new), forKey: Self.key)
        }
        return result
    }

    /// The soonest that is still to come.
    var next: (item: PlannedReminder, at: Date)? {
        let date = now()
        guard let item = list.inOrder(at: date).first, let at = item.next(after: date) else { return nil }
        return (item, at)
    }

    /// Adds it, or changes the one with its ID. This is the only thing that asks for notifications.
    /// False if it has no words, or if all of it is over.
    @discardableResult func save(_ item: PlannedReminder) async -> Bool {
        guard put(item) else { return false }
        await askAndSchedule()
        return true
    }

    /// The same for a voice reply, which cannot wait for the notifications to be set.
    func keep(_ item: PlannedReminder) -> Bool {
        guard put(item) else { return false }
        Task { await askAndSchedule() }
        return true
    }

    private func put(_ item: PlannedReminder) -> Bool { item.last > now() && change { $0.put(item) } }

    private func askAndSchedule() async {
        if await alerts.permission() == .notAsked { _ = await alerts.askPermission() }
        await schedule()
    }

    /// Returns it, for Undo. Whoever watches `list` then sets the notifications again.
    @discardableResult func remove(_ id: PlannedReminder.ID) -> PlannedReminder? { change { $0.remove(id) } }
    func restore(_ item: PlannedReminder) { change { _ = $0.put(item) } }

    func clear() {
        list = ReminderList()
        defaults.removeObject(forKey: Self.key)
    }

    /// Makes the notifications match the list. One task does the work and starts over if the list
    /// changed meanwhile, so an old list never lands last.
    func schedule() async {
        isStale = true
        if work == nil {
            work = Task {
                while isStale {
                    isStale = false
                    await setAlerts()
                }
                work = nil
            }
        }
        await work?.value
    }

    private func setAlerts() async {
        let date = now()
        change { $0.dropOld(at: date) }
        let wanted = list.alerts(after: date)
        permission = await alerts.permission()
        guard permission == .allowed else {
            // Old ones may still be waiting from before, and would come if notifications were turned on again
            // with the app closed. A deleted or changed reminder must not.
            _ = await alerts.replaceReminders(with: [])
            notice = wanted.isEmpty ? nil : permission == .denied ? .notificationsOff : .notAsked
            return
        }
        let refused = await alerts.replaceReminders(with: Array(wanted.prefix(ReminderList.mostAlerts)))
        let later = wanted.count - ReminderList.mostAlerts
        notice = refused > 0 ? .refused : later > 0 ? .later(later) : nil
    }
}

/// The notifications for reminders. It leaves those for timers and thawing alone.
@MainActor protocol ReminderAlerting: AnyObject {
    func permission() async -> AlertPermission
    func askPermission() async -> AlertPermission
    /// Makes these the only ones waiting. Returns how many iOS refused.
    func replaceReminders(with alerts: [ReminderList.Alert]) async -> Int
}
