import Foundation
import SwiftData
import Testing

@testable import Benchside

@MainActor @Suite struct TimerBoardTests {
    private typealias F = TimerFixtures

    private final class Clock { var now = TimerFixtures.start }
    private let clock = Clock()
    private let alerts = FakeAlerts()
    private let store = FakeTimerStore()

    private func board() -> TimerBoard {
        let clock = clock
        return TimerBoard(alerts: alerts, store: store, now: { clock.now })
    }

    private func minutes(_ count: Double) -> TimeSpan { TimeSpan(count, .minutes) }

    @Test func startingATimerSavesItAndSetsItsAlert() async throws {
        let board = board()
        let id = try board.start(name: "sample", duration: minutes(10))
        await board.settled()
        #expect(store.saved.map(\.id) == [id])
        #expect(alerts.pending.map(\.date) == [F.at(600)])
        #expect(alerts.pending.first?.title == "Sample: time's up")
        #expect(board.notice == nil)
    }

    @Test func permissionIsAskedForOnlyWhenATimerStarts() async throws {
        alerts.state = .notAsked
        let board = board()
        board.refresh()
        await board.settled()
        #expect(alerts.asked == 0)
        try board.start(name: nil, duration: minutes(1))
        await board.settled()
        #expect(alerts.asked == 1)
        #expect(alerts.pending.count == 1)
    }

    @Test func withoutPermissionTheAppSaysSo() async throws {
        alerts.state = .notAsked
        alerts.answer = .denied
        let board = board()
        try board.start(name: nil, duration: minutes(1))
        await board.settled()
        #expect(board.notice == .notificationsOff)
        #expect(alerts.pending.isEmpty)
        alerts.state = .allowed
        board.refresh()
        await board.settled()
        #expect(board.notice == nil)
        #expect(alerts.pending.count == 1)
    }

    @Test func eachChangeMovesTheAlerts() async throws {
        let board = board()
        let id = try board.start(name: "sample", duration: minutes(10))
        clock.now = F.at(60)
        board.pause(id)
        await board.settled()
        #expect(alerts.pending.isEmpty)
        clock.now = F.at(100)
        board.resume(id)
        await board.settled()
        #expect(alerts.pending.map(\.date) == [F.at(640)])
        #expect(store.saved == board.timers.runs)
        board.remove(id)
        await board.settled()
        #expect(alerts.pending.isEmpty)
        #expect(store.saved.isEmpty)
    }

    @Test func aChangeDuringSchedulingIsNotLost() async throws {
        let board = board()
        alerts.isHeld = true
        try board.start(name: "a", duration: minutes(1))
        await until { alerts.isWaiting }
        try board.start(name: "b", duration: minutes(2))
        alerts.letGo()
        await board.settled()
        #expect(alerts.pending.map(\.date) == [F.at(60), F.at(120)])
        #expect(alerts.replacements == 2)
    }

    @Test func tooManyAlertsIsReported() async throws {
        let board = board()
        let stage = TimerProgram.Stage(steps: [F.step("Step one", 10), F.step("Step two", 20)], repeats: 50)
        try board.start(name: "long", program: TimerProgram(stages: [stage]))
        await board.settled()
        #expect(alerts.pending.count == 64)
        // 100 steps: 49 later cycles, 50 inner steps and the finish.
        #expect(board.notice == .alertsLeftOut(36))
    }

    @Test func moreTimersThanIOSCanHoldIsReported() async throws {
        let board = board()
        for _ in 0..<65 { try board.start(name: nil, duration: minutes(1)) }
        await board.settled()
        #expect(board.notice == .timersWithoutAlert(1))
    }

    @Test func aRefusedAlertIsReported() async throws {
        alerts.failures = 2
        let board = board()
        try board.start(name: nil, duration: minutes(1))
        await board.settled()
        #expect(board.notice == .alertsFailed(2))
    }

    @Test func timersComeBackAfterTheAppIsClosed() async throws {
        try board().start(name: "sample", duration: minutes(10))
        clock.now = F.at(120)
        let next = board()
        #expect(next.timers.runs.first?.timeLeftInStep(at: clock.now) == minutes(8))
        next.refresh()
        await next.settled()
        #expect(alerts.pending.map(\.date) == [F.at(600)])
    }

    @Test func storageTroubleIsReported() throws {
        store.unreadable = 1
        #expect(board().storageNotice == .unreadable(1))
        store.isBroken = true
        let board = board()
        #expect(board.storageNotice == .notSaved)
        try board.start(name: nil, duration: minutes(1))
        #expect(board.timers.runs.count == 1)
        #expect(board.storageNotice == .notSaved)
    }

    // MARK: SwiftData

    @Test func theRealStoreKeepsOrderAndChanges() throws {
        let container = try TimerStore.container(inMemory: true)
        let store = TimerStore(container: container)
        var runs = try [3.0, 1, 2].map { try F.single($0 * 60) }
        try store.save(runs)
        runs[0].pause(at: F.at(5))
        runs.remove(at: 1)
        try store.save(runs)
        let loaded = try TimerStore(container: container).load()
        #expect(loaded.runs == runs)
        #expect(loaded.unreadable == 0)
    }

    @Test func oneUnreadableTimerDoesNotLoseTheRest() throws {
        let container = try TimerStore.container(inMemory: true)
        let store = TimerStore(container: container)
        let run = try F.single(60)
        try store.save([run])
        let context = ModelContext(container)
        context.insert(StoredTimer(id: UUID(), order: 5, data: Data("nonsense".utf8)))
        try context.save()
        let loaded = try TimerStore(container: container).load()
        #expect(loaded.runs == [run])
        #expect(loaded.unreadable == 1)
    }
}
