import Foundation
import SwiftUI
import UserNotifications

/// Local, like the timer alerts. iOS delivers it even when the app is closed.
extension NotificationAlerts: ThawAlerting {
    private static let thawID = "thaw.reminder"

    func replace(with reminder: ThawReminder?) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard let reminder else {
            center.removePendingNotificationRequests(withIdentifiers: [Self.thawID])
            return true
        }
        let content = UNMutableNotificationContent()
        content.title = Copy.text("thaw.alert.title")
        content.body = Copy.text("thaw.alert.body", reminder.things.joined(separator: ", "))
        content.sound = .default
        // By the clock on the wall, unlike a timer, so it is still the evening after a flight.
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        // The same name replaces the one before it.
        return (try? await center.add(UNNotificationRequest(identifier: Self.thawID, content: content, trigger: trigger))) != nil
    }
}

extension View {
    /// Keeps the notification in step with the plan, whichever screen changed it.
    func keepsThawReminder(_ thaw: ThawBook) -> some View { modifier(ThawKeeper(thaw: thaw)) }
}

private struct ThawKeeper: ViewModifier {
    let thaw: ThawBook

    func body(content: Content) -> some View {
        content.task(id: thaw.reminder) { await thaw.schedule() }
    }
}
