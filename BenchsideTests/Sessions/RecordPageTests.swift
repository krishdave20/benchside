import Foundation
import Testing

@testable import Benchside

/// A protocol followed without a session has to be found in the Notebook, once.
@MainActor @Suite struct RecordPageTests {
    private typealias F = ProtocolFixtures
    private typealias W = WeekFixtures
    private final class Clock { var now = ProtocolFixtures.start }

    private let clock = Clock()
    private let log: SessionLog
    private let board: TimerBoard
    private let desk: ProtocolDesk
    private let item: SavedProtocol

    init() throws {
        let clock = clock
        let library = ItemKeeper<SavedProtocol>(store: FakeItemStore<SavedProtocol>())
        log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { clock.now })
        board = TimerBoard(alerts: NoAlerts(), store: nil, now: { clock.now })
        desk = ProtocolDesk(
            runs: FakeItemStore<FollowedRun>(), library: library, timers: board, log: log, now: { clock.now }, startsTimers: { false })
        var content = F.content()
        content.steps[1].timer = F.minutes(5)
        item = try #require(library[try library.add(content)])
    }

    @Test func aRunWithoutASessionHasItsOwnPageAndStartsNone() throws {
        let id = try desk.start(item)
        #expect(desk.outside(log).isEmpty, "opened and nothing done yet")
        try desk.next(id)
        #expect(desk.outside(log).map(\.id) == [id])
        // The microphone and the awake screen follow this.
        #expect(!log.isInSession && log.all.isEmpty)
        try desk.note(id, " Tube cracked ")
        #expect(log.notes.compactMap(\.note?.text) == ["Tube cracked"])
        try desk.startTimer(id)
        try desk.finish(id)
        let run = try #require(desk.outside(log).first)
        #expect(run.run.steps[0].isSettled && run.timers.count == 1 && run.run.hasNotes)
    }

    @Test func aRunInASessionIsNotListedTwice() throws {
        log.start()
        let id = try desk.start(item)
        try desk.note(id, "before the first step")
        #expect(desk.outside(log).isEmpty, "it began in the session")
        try desk.next(id)
        clock.now = F.at(100)
        log.end()
        try desk.next(id)
        #expect(desk.outside(log).isEmpty)
        #expect(log.notes.count == 1)
    }

    @Test func pagesAreInOrderAndSoAreTheProtocols() throws {
        let id = try desk.start(item)
        try desk.next(id)
        clock.now = F.at(500)
        log.start()
        log.end()
        let runs = desk.outside(log)
        #expect(RecordPage.all(log.all, runs).map(\.startedAt) == [F.at(500), F.start])
        let shelf = try #require(ProtocolShelf.all(from: log.all, runs: runs).first)
        #expect(shelf.id == .saved(item.id) && shelf.name == "Example")
        #expect(shelf.pages.map(\.id) == [id] && shelf.sessions.isEmpty)
        #expect(SessionText().contents(0, runs: 1, notes: 0) == "1 run")
        #expect(SessionText().contents(2, runs: 3, notes: 1) == "2 sessions, 3 runs, 1 note")
    }

    // MARK: The way back to a run

    @Test func theRunTouchedLastComesFirstUntilItIsOld() throws {
        let first = try desk.start(item)
        clock.now = F.at(60)
        let other = try #require(try? SavedProtocol(bench: BenchProtocol(F.content(["Only step"]))))
        let second = try desk.start(other)
        #expect(desk.leftOff(now: F.at(61)).map(\.id) == [second, first])
        clock.now = F.at(120)
        try desk.next(first)
        #expect(desk.leftOff(now: F.at(121)).map(\.id) == [first, second])
        #expect(RunText().whereItIs(try #require(desk[first])) == "Example. Step 2 of 3: Step B")
        #expect(desk.leftOff(now: F.at(90 + ProtocolDesk.fresh)).map(\.id) == [first])
        try desk.finish(first)
        #expect(desk.leftOff(now: F.at(121)).map(\.id) == [second])
        try desk.next(second)
        #expect(!RunText().whereItIs(try #require(desk[second])).contains("held."))
    }

    @Test func aTimerLeadsToItsStep() throws {
        let id = try desk.start(item)
        try desk.next(id)
        try desk.startTimer(id)
        let timer = try #require(board.timers.runs.first?.id)
        let own = try board.start(name: "Gel", duration: TimeSpan(5, .minutes))
        // The person may have moved on. The timer is still for step 2.
        try desk.next(id)
        let found = try #require(desk.step(with: timer))
        #expect(found.item.id == id && RunText().leads(to: found.step, of: found.item) == "Example, step 2 of 3")
        #expect(desk.step(with: own) == nil)
        try desk.finish(id)
        #expect(desk.step(with: timer) == nil)
    }

    @Test func aDeletedRunComesBack() throws {
        let id = try desk.start(item)
        try desk.next(id)
        try desk.finish(id)
        let offer = desk.delete(try #require(desk[id]), isInSession: false)
        #expect(desk.outside(log).isEmpty && offer.words == Copy.text("past.deleted.own"))
        offer.undo()
        #expect(desk.outside(log).map(\.id) == [id])
    }

    // MARK: What a session without a name says

    @Test func aSessionIsCalledAfterWhatWasDone() throws {
        let text = SessionText()
        #expect(text.done(in: try W.session([])) == nil)
        #expect(text.done(in: try W.session([W.note("so tired", [.dump])])) == nil)
        #expect(text.done(in: try W.session([W.note("lane 3"), W.note("lane 4")])) == "lane 3")
        #expect(text.done(in: try W.session([W.note("lane 3"), W.step("Spin"), W.step("Wash")])) == "Example")
        let readings = ["cycles", "voltage", "speed"].map { LogEntry.Content.reading(LoggedValue($0, .count(3))) }
        #expect(text.done(in: try W.session(readings)) == "Cycles, Voltage and 1 more")
    }
}
