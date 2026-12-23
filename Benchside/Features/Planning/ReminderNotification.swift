import SwiftUI
import UserNotifications

extension NotificationAlerts: ReminderAlerting {
    private nonisolated static let reminderPrefix = "reminder."

    func replaceReminders(with alerts: [ReminderList.Alert]) async -> Int {
        let center = UNUserNotificationCenter.current()
        let requests = alerts.map { Self.request(for: $0, now: .now) }
        let wanted = Set(requests.map(\.identifier))
        let stale = await center.pendingNotificationRequests().map(\.identifier)
            .filter { $0.hasPrefix(Self.reminderPrefix) && !wanted.contains($0) }
        center.removePendingNotificationRequests(withIdentifiers: stale)
        var refused = 0
        for request in requests { do { try await center.add(request) } catch { refused += 1 } }
        return refused
    }

    nonisolated static func request(for alert: ReminderList.Alert, now: Date) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = alert.words
        content.body = ReminderText().body(alert)
        content.sound = .default
        content.threadIdentifier = "\(reminderPrefix)\(alert.reminder.uuidString)"
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(0.1, alert.at.timeIntervalSince(now)), repeats: false)
        // Named by the reminder and the number, so setting it again leaves one.
        return UNNotificationRequest(
            identifier: "\(reminderPrefix)\(alert.reminder.uuidString).\(alert.number)", content: content, trigger: trigger)
    }
}

extension View {
    /// Sets the notifications again after each change, and whenever the app is opened.
    func keepsReminders(_ book: ReminderBook) -> some View { modifier(ReminderKeeper(book: book)) }
}

private struct ReminderKeeper: ViewModifier {
    let book: ReminderBook
    @Environment(\.scenePhase) private var phase

    private struct Moment: Hashable {
        let list: ReminderList
        let isOpen: Bool
    }

    func body(content: Content) -> some View {
        content.task(id: Moment(list: book.list, isOpen: phase == .active)) { await book.schedule() }
    }
}
