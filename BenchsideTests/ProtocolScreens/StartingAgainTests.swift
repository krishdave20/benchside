import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct StartingAgainTests {
    private typealias F = ProtocolFixtures

    private final class Clock { var now = ProtocolFixtures.start }
    private final class FakeTimers: TimerStarting {
        func start(name: String?, program: TimerProgram) throws -> TimerRun.ID { UUID() }
    }

    private let clock = Clock()
    private let sessionStore = FakeItemStore<Session>()
    private let library = ItemKeeper<SavedProtocol>(store: FakeItemStore<SavedProtocol>())
    private let log: SessionLog
    private let desk: ProtocolDesk
    private let id: UUID

    init() throws {
        let clock = clock
        log = SessionLog(sessions: sessionStore, notes: FakeItemStore<LogEntry>(), now: { clock.now })
        desk = ProtocolDesk(
            runs: FakeItemStore<FollowedRun>(), library: library, timers: FakeTimers(), log: log, now: { clock.now })
        var content = F.content()
        content.steps[0].timer = F.minutes(5)
        id = try library.add(content)
    }

    private func made(_ volume: Double) -> LoggedCalculation {
        let item = RecordedItem(.volume, .volume(Volume(volume, .microliters)))
        return LoggedCalculation(CalculationRecord(
            kind: CalculationKind.allCases[0], inputs: [], formula: "", results: [item], warnings: []))
    }

    /// A whole run in a session of its own, with one calculation and one timer started by hand.
    private func firstRun(changing: Bool = false) throws -> UUID {
        log.start()
        let run = try desk.start(try #require(library[id]))
        if changing {
            var step = try #require(desk[run]?.run.steps[1])
            step.step.notes = "Slowly"
            try desk.changeStep(run, step.id, to: step.step)
        }
        try desk.startTimer(run)
        let stepTimer = try #require(desk[run]?.timers.values.first)
        log.add(.timer(TimerEvent(timer: stepTimer, name: "Step A", kind: .started(F.minutes(5)))))
        log.add(.timer(TimerEvent(timer: UUID(), name: "Kettle", kind: .started(F.minutes(3)))))
        log.add(.calculation(made(10)))
        clock.now += 60
        try desk.next(run)
        try desk.finish(run)
        log.end()
        clock.now += 3600
        return run
    }

    @Test func itShowsWhatItCopiesAndStartsNothing() throws {
        let run = try firstRun()
        let again = try #require(desk.again(run))
        #expect(again.content == library[id]?.content)
        #expect(again.last.calculations == [made(10)])
        // The timer of a step comes with the step.
        #expect(again.last.timers == [.init(name: "Kettle", program: F.minutes(3))])
        #expect(again.differences.isEmpty)
        #expect(desk.underWay.isEmpty)
    }

    @Test func theNewRunStartsAtTheTopWithTheNumbers() throws {
        let run = try firstRun()
        let new = try #require(try desk.startAgain(run))
        #expect(new != run)
        #expect(desk[new]?.run.position == 0)
        #expect(desk[new]?.last?.calculations == [made(10)])
        #expect(desk[new]?.run.startedVersion == library[id]?.bench.version)
        // Nothing from last time is written down as if it happened today.
        #expect(log.past.count == 1)
        #expect(try desk.startAgain(run) == new)
    }

    @Test func changesMadeOnTheWayComeAlong() throws {
        let run = try firstRun(changing: true)
        #expect(desk.again(run)?.differences.count == 1)
        let new = try #require(try desk.startAgain(run))
        #expect(desk[new]?.run.steps[1].step.notes == "Slowly")
        // It is not how the protocol is saved, so saving over it is not offered.
        #expect(!desk.canSaveEdits(new))
    }

    @Test func anEditSinceThenIsShownAndCanBeUsed() throws {
        let run = try firstRun()
        var item = try #require(library[id])
        try item.bench.edit { $0.steps[0].timer = F.minutes(8) }
        library.put(item)
        let old = try #require(desk.again(run)).content.steps[0]
        #expect(desk.again(run)?.differences == [.changed(from: old, to: item.content.steps[0])])
        let now = try #require(try desk.startAgain(run, asSavedNow: true))
        #expect(desk[now]?.run.steps[0].step.timer == F.minutes(8))
        try desk.finish(now)
        let then = try #require(try desk.startAgain(run))
        #expect(desk[then]?.run.steps[0].step.timer == F.minutes(5))
    }

    @Test func aDeletedProtocolCanStillBeRepeated() throws {
        let run = try firstRun()
        library.remove(id)
        #expect(desk.again(run)?.saved == nil)
        let new = try #require(try desk.startAgain(run))
        #expect(desk[new]?.run.steps.count == 3)
    }

    @Test func aRepeatOfARepeatKeepsTheNumbers() throws {
        let second = try #require(try desk.startAgain(try firstRun()))
        clock.now += 60
        try desk.next(second)
        try desk.finish(second)
        #expect(desk.again(second)?.last.calculations == [made(10)])
    }

    @Test func onlyWhatHappenedDuringTheRunCountsInASharedSession() throws {
        log.start()
        log.add(.calculation(made(1)))
        clock.now += 60
        let one = try desk.start(try #require(library[id]))
        try desk.next(one)
        log.add(.calculation(made(2)))
        try desk.finish(one)
        clock.now += 60
        let two = try desk.start(try #require(library[id]))
        try desk.next(two)
        log.add(.calculation(made(3)))
        try desk.finish(two)
        #expect(desk.again(one)?.last.calculations == [made(2)])
        #expect(desk.again(two)?.last.calculations == [made(3)])
        #expect(desk.finished(in: try #require(log.current)).map(\.id) == [one, two])
        #expect(desk.lastRun(of: id)?.id == two)
    }
}
