import Foundation

/// The tests can take a picture of every screen, with made-up data. The app that hosts them then shows
/// nothing, opens none of the saved files and leaves the timer alerts alone. See `ScreenPictures`.
enum PictureRun {
    static let key = "ERLEN_PICTURES"

    static var isOn: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment[key] == "1"
        #else
        false
        #endif
    }
}

/// Sets no alerts and removes none.
@MainActor final class NoAlerts: AlertScheduling, ThawAlerting, ReminderAlerting {
    func permission() async -> AlertPermission { .notAsked }
    func askPermission() async -> AlertPermission { .notAsked }
    func replaceAll(with requests: [AlertRequest]) async -> Int { 0 }
    func replace(with reminder: ThawReminder?) async -> Bool { true }
    func replaceReminders(with alerts: [ReminderList.Alert]) async -> Int { 0 }
}
