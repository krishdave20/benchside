import Foundation
import Observation

/// Keeps the thaw list, and one notification for the evening before.
@MainActor @Observable final class ThawBook {
    enum Notice: Hashable {
        case notificationsOff, refused
        /// On, but this phone never asked. The list came with a backup from another one.
        case notAsked
    }

    private(set) var list: ThawList
    private(set) var notice: Notice?
    private let book: DayBook
    private let alerts: any ThawAlerting
    private let defaults: UserDefaults
    private let now: () -> Date
    private static let key = "thaw.list"

    init(book: DayBook, alerts: any ThawAlerting, defaults: UserDefaults = .standard, now: @escaping () -> Date = { .now }) {
        self.book = book
        self.alerts = alerts
        self.defaults = defaults
        self.now = now
        list = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(ThawList.self, from: $0) } ?? ThawList()
    }

    /// Every change is saved at once. Returns what `edit` returns.
    @discardableResult func change<Result>(_ edit: (inout ThawList) -> Result) -> Result {
        var new = list
        let result = edit(&new)
        if new != list {
            list = new
            defaults.set(try? JSONEncoder().encode(new), forKey: Self.key)
        }
        return result
    }

    /// Whoever watches `reminder` then takes the notification away.
    func clear() {
        list = ThawList()
        defaults.removeObject(forKey: Self.key)
    }

    /// The protocols that have not begun, which are the only ones to thaw for. Today's can be marked too,
    /// for the plan to say so, and for the next time.
    var protocols: [DayBook.Row] { book.tomorrow + book.rows.filter { $0.state == .waiting } }

    /// Changes with the plan, the protocols and the list, so whoever watches it knows to set it again.
    var reminder: ThawReminder? {
        list.reminder(for: book.tomorrow.map { .init(id: $0.id, materials: $0.materials) }, on: book.nextDay, now: now())
    }

    /// The day the reminder is about, and the evening before it.
    var evening: Date? { list.evening(before: book.nextDay) }

    var isTooLate: Bool { evening.map { $0 <= now() } ?? true }

    /// Turning it on is the only thing that asks for notifications.
    func setOn(_ isOn: Bool) async {
        change { $0.isOn = isOn }
        if isOn, await alerts.permission() == .notAsked { _ = await alerts.askPermission() }
        await schedule()
    }

    /// Makes the notification match the plan.
    func schedule() async {
        let wanted = reminder
        let permission = await alerts.permission()
        let isSet = await alerts.replace(with: permission == .allowed ? wanted : nil)
        // Something changed meanwhile, and a newer call has the last word.
        guard wanted == reminder else { return }
        notice = switch permission {
        case .denied where list.isOn: .notificationsOff
        case .notAsked where list.isOn: .notAsked
        default: isSet ? nil : .refused
        }
    }
}

/// The one thaw notification. It leaves the timer alerts alone.
@MainActor protocol ThawAlerting: AnyObject {
    func permission() async -> AlertPermission
    func askPermission() async -> AlertPermission
    /// Nil takes it away. Returns false if iOS refused.
    func replace(with reminder: ThawReminder?) async -> Bool
}
