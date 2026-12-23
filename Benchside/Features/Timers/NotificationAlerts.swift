import Foundation
import UserNotifications

/// Local notifications. iOS delivers them even when the app is suspended or closed.
@MainActor final class NotificationAlerts: NSObject, AlertScheduling {
    private let center = UNUserNotificationCenter.current()

    private let door: AlertDoor

    /// Make this at launch. iOS asks the delegate what to do with alerts while the app is open, and tells
    /// it about a tap, also one that started the app.
    init(door: AlertDoor) {
        self.door = door
        super.init()
        center.delegate = self
    }

    func permission() async -> AlertPermission {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .notAsked
        case .denied: .denied
        default: .allowed
        }
    }

    func askPermission() async -> AlertPermission {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        return await permission()
    }

    func replaceAll(with requests: [AlertRequest]) async -> Int {
        let wanted = Set(requests.map(\.id))
        let stale = await center.pendingNotificationRequests().map(\.identifier)
            .filter { $0.hasPrefix(AlertRequest.prefix) && !wanted.contains($0) }
        // Stale ones go first to make room. One that stays the same is never missing in between.
        center.removePendingNotificationRequests(withIdentifiers: stale)
        var refused = 0
        for request in requests {
            do { try await center.add(Self.request(for: request, now: .now)) } catch { refused += 1 }
        }
        return refused
    }

    nonisolated static func request(for alert: AlertRequest, now: Date) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = alert.title
        content.body = alert.body
        content.sound = .default
        content.threadIdentifier = AlertRequest.prefix + alert.timer.uuidString
        // Counts seconds rather than naming a clock time, so a new time zone does not move it.
        // iOS crashes the app on zero or less.
        let wait = max(0.1, alert.date.timeIntervalSince(now))
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)
        return UNNotificationRequest(identifier: alert.id, content: content, trigger: trigger)
    }
}

extension NotificationAlerts: UNUserNotificationCenterDelegate {
    /// Without this, iOS shows nothing while the app is open. It calls from its own thread,
    /// hence `nonisolated`.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    /// A tap. `RootView` opens what the alert was about.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
            let tap = AlertTap(notification: response.notification.request.identifier) {
            Task { @MainActor in self.door.tapped = tap }
        }
        completionHandler()
    }
}
