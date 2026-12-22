import Foundation

@testable import Benchside

@MainActor final class FakeAlerts: AlertScheduling {
    var state = AlertPermission.allowed
    var answer = AlertPermission.allowed
    var failures = 0
    private(set) var asked = 0
    private(set) var replacements = 0
    private(set) var pending: [AlertRequest] = []
    /// Set to hold `replace` until `letGo`, so a test can change things meanwhile.
    var isHeld = false
    private var waiting: CheckedContinuation<Void, Never>?
    var isWaiting: Bool { waiting != nil }

    func permission() async -> AlertPermission { state }

    func askPermission() async -> AlertPermission {
        asked += 1
        state = answer
        return answer
    }

    func replaceAll(with requests: [AlertRequest]) async -> Int {
        if isHeld { await withCheckedContinuation { waiting = $0 } }
        replacements += 1
        pending = requests
        return failures
    }

    func letGo() {
        isHeld = false
        waiting?.resume()
        waiting = nil
    }
}

@MainActor final class FakeTimerStore: TimerStoring {
    struct Broken: Error {}
    var saved: [TimerRun] = []
    var unreadable = 0
    var isBroken = false

    func load() throws -> SavedTimers {
        if isBroken { throw Broken() }
        return SavedTimers(runs: saved, unreadable: unreadable)
    }

    func save(_ runs: [TimerRun]) throws {
        if isBroken { throw Broken() }
        saved = runs
    }
}
