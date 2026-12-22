import Foundation

enum AlertPermission: Sendable {
    case notAsked, denied, allowed
}

/// One notification to hand to iOS.
struct AlertRequest: Hashable, Sendable {
    static let prefix = "timer."

    /// Made from the timer and the time, so setting the same alert twice leaves one.
    let id: String
    let timer: TimerRun.ID
    let date: Date
    let title: String
    let body: String
}

@MainActor protocol AlertScheduling: AnyObject {
    func permission() async -> AlertPermission
    /// Shows the iOS prompt.
    func askPermission() async -> AlertPermission
    /// Makes `requests` the only timer alerts waiting. Returns how many iOS refused.
    func replaceAll(with requests: [AlertRequest]) async -> Int
}
