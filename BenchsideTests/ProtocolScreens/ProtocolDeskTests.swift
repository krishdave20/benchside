import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct ProtocolDeskTests {
    private typealias F = ProtocolFixtures

    private final class Clock { var now = ProtocolFixtures.start }
    private final class FakeTimers: TimerStarting {
        struct Refused: Error {}
        var started: [(id: UUID, name: String?)] = []
        var isBroken = false
        func start(name: String?, program: TimerProgram) throws -> TimerRun.ID {
            if isBroken { throw Refused() }
            started.append((UUID(), name))
            return started[started.count - 1].id
        }
    }

    private let clock = Clock()
    private let timers = FakeTimers()
    private let runStore = FakeItemStore<FollowedRun>()
    private let sessionStore = FakeItemStore<Session>()
    private let library = ItemKeeper<SavedProtocol>(store: FakeItemStore<SavedProtocol>())
    private let log: SessionLog
    private let item: SavedProtocol

    init() throws {
        let clock = clock
        log = SessionLog(sessions: sessionStore, notes: FakeItemStore<LogEntry>(), now: { clock.now })
        var content = F.content()
        content.steps[1].timer = F.minutes(5)
        let id = try library.add(content)
        item = try #require(library[id])
    }

    private func desk(startsTimers: Bool = false) -> ProtocolDesk {
        let clock = clock
        return ProtocolDesk(
            runs: runStore, library: library, timers: timers, log: log, now: { clock.now }, startsTimers: { startsTimers })
    }

    @Test func thePlaceIsKeptWhenTheAppCloses() throws {
        let desk = desk()
        let id = try desk.start(item)
        try desk.next(id)
        let again = self.desk()
        #expect(again[id] == desk[id])
        #expect(again[id]?.run.current?.step.name == "Step B")
        #expect(again.underWay.map(\.id) == [id])
    }

    @Test func finishedRunsAreNewestFirstAndCanBeDeleted() throws {
        let desk = desk()
        let first = try desk.start(item)
        try desk.finish(first)
        clock.now = F.at(100)
        let second = try desk.start(item)
        #expect(desk.finished(of: item.id).map(\.id) == [first])
        try desk.finish(second)
        #expect(desk.finished(of: item.id).map(\.id) == [second, first])
        let removed = try #require(desk[second])
        desk.remove(second)
        #expect(self.desk().finished(of: item.id).map(\.id) == [first])
        desk.restore(removed)
        #expect(self.desk().finished(of: item.id).map(\.id) == [second, first])
    }

    @Test func startingAgainGoesBackToTheRunUnderWay() throws {
        let desk = desk()
        let first = try desk.start(item)
        try desk.next(first)
        #expect(try desk.start(item) == first)
        #expect(desk[first]?.run.position == 1)
        try desk.finish(first)
        #expect(try desk.start(item) != first)
    }

    @Test func aProtocolWithoutStepsIsRefused() throws {
        let empty = try #require(library[try library.add(ProtocolContent(name: "Empty"))])
        #expect(throws: ProtocolRun.Problem.noSteps) { try desk().start(empty) }
        #expect(runStore.saved.isEmpty)
    }

    @Test func aRefusedMoveSavesNothing() throws {
        let desk = desk()
        let id = try desk.start(item)
        let saved = runStore.saved
        #expect(throws: ProtocolRun.Problem.atFirstStep) { try desk.back(id) }
        #expect(throws: ProtocolRun.Problem.emptyNote) { try desk.note(id, "  ") }
        #expect(runStore.saved == saved)
        #expect(log.notes.isEmpty)
    }

    @Test func eachAttemptHasItsOwnTimer() throws {
        let desk = desk()
        let id = try desk.start(item)
        try desk.startTimer(id)
        #expect(timers.started.isEmpty)
        try desk.next(id)
        try desk.startTimer(id)
        let step = try #require(desk[id]?.run.current)
        #expect(timers.started.map(\.name) == ["Step B"])
        #expect(desk[id]?.timers[step.id] == timers.started[0].id)
        try desk.redo(id)
        let repeated = try #require(desk[id]?.run.current)
        #expect(repeated.step.name == "Step B")
        #expect(desk[id]?.timers[repeated.id] == nil)
        #expect(desk[id]?.timers[step.id] == timers.started[0].id)
    }

    @Test func aTimerThatFailsToStartIsNotRecorded() throws {
        let desk = desk()
        let id = try desk.start(item)
        try desk.next(id)
        timers.isBroken = true
        #expect(throws: FakeTimers.Refused.self) { try desk.startTimer(id) }
        #expect(desk[id]?.timers.isEmpty == true)
    }

    // MARK: Timers that start with the step

    @Test func aTimerStartsWithItsStepOnlyWhenAsked() throws {
        let quiet = desk()
        let first = try quiet.start(item)
        try quiet.next(first)
        #expect(timers.started.isEmpty)
        try quiet.finish(first)
        let desk = desk(startsTimers: true)
        let id = try desk.start(item)
        #expect(timers.started.isEmpty)
        try desk.next(id)
        #expect(timers.started.map(\.name) == ["Step B"])
        let step = try #require(desk[id]?.run.current)
        #expect(desk[id]?.timers[step.id] == timers.started[0].id)
    }

    @Test func nothingStartsOnTheWayBack() throws {
        let desk = desk(startsTimers: true)
        let id = try desk.start(item)
        try desk.next(id)
        try desk.next(id)
        try desk.back(id)
        try desk.reopenLast(id)
        #expect(try desk.start(item) == id)
        #expect(self.desk(startsTimers: true)[id] == desk[id])
        #expect(timers.started.count == 1)
        try desk.redo(id)
        #expect(timers.started.count == 2)
    }

    @Test func aTimerThatFailsDoesNotUndoTheMove() throws {
        let desk = desk(startsTimers: true)
        let id = try desk.start(item)
        timers.isBroken = true
        try desk.next(id)
        #expect(desk[id]?.run.current?.step.name == "Step B")
        #expect(desk[id]?.timers.isEmpty == true)
    }

    @Test func settledStepsAndNotesGoIntoTheSession() throws {
        log.start()
        let desk = desk()
        let id = try desk.start(item)
        try desk.next(id)
        try desk.note(id, " Tube cracked ")
        try desk.skip(id, reason: "no tube")
        try desk.back(id)
        try desk.next(id)
        let entries = try #require(log.current?.entries.map(\.content))
        #expect(entries.count == 3)
        guard case .step(let first) = entries[0], case .note(let note) = entries[1], case .step(let second) = entries[2] else {
            Issue.record("wrong kinds of entry")
            return
        }
        #expect(first.step.outcome == .done(at: F.start))
        #expect(first.protocolName == "Example")
        #expect(note.text == "Tube cracked")
        #expect(second.step.outcome == .skipped(reason: "no tube", at: F.start))
    }

    @Test func outsideASessionTheRunStillHasTheNote() throws {
        let desk = desk()
        let id = try desk.start(item)
        let step = try #require(desk[id]?.run.current?.id)
        try desk.note(id, "Tube cracked")
        #expect(desk[id]?.run.notes(on: step) == ["Tube cracked"])
        #expect(sessionStore.saved.isEmpty)
        // It is a note like any other, so the Notebook has it too.
        #expect(log.notes.compactMap(\.note?.text) == ["Tube cracked"])
    }

    @Test func changesStayInTheRunUntilTheyAreSaved() throws {
        let desk = desk()
        let id = try desk.start(item)
        var step = try #require(desk[id]?.run.steps[2])
        step.step.name = "Step X"
        try desk.changeStep(id, step.id, to: step.step)
        try desk.add(id, ProtocolStep(name: "Step D"), before: nil)
        #expect(library[item.id] == item)
        #expect(desk.hasUnsavedEdits(id))
        #expect(desk.canSaveEdits(id))
        try desk.saveEdits(id)
        #expect(library[item.id]?.content.steps.map(\.name) == ["Step A", "Step B", "Step X", "Step D"])
        #expect(library[item.id]?.bench.version == 2)
        #expect(!desk.hasUnsavedEdits(id))
    }

    @Test func anEditMadeElsewhereIsNeverOverwritten() throws {
        let desk = desk()
        let id = try desk.start(item)
        try desk.add(id, ProtocolStep(name: "Step D"), before: nil)
        try library.edit(item.id) { $0.notes = "Changed" }
        #expect(!desk.canSaveEdits(id))
        #expect(throws: ProtocolRun.Problem.protocolChanged(version: 2)) { try desk.saveEdits(id) }
        #expect(library[item.id]?.content.steps.count == 3)
        try desk.saveEditsAsCopy(id) { "Copy \($0)" }
        #expect(library.items.map(\.content.steps.count) == [3, 4])
        #expect(!desk.hasUnsavedEdits(id))
    }

    @Test func aRunOutlivesItsProtocol() throws {
        let desk = desk()
        let id = try desk.start(item)
        library.remove(item.id)
        try desk.next(id)
        #expect(desk.underWay.map(\.name) == ["Example"])
        #expect(!desk.canSaveEdits(id))
        try desk.finish(id)
        #expect(self.desk()[id]?.run.isEnded == true)
    }

    @Test func aMoveThatIsNotSavedIsSaid() throws {
        let desk = desk()
        let id = try desk.start(item)
        runStore.isBroken = true
        try desk.next(id)
        #expect(desk[id]?.run.position == 1)
        #expect(desk.isNotSaved)
        runStore.isBroken = false
        try desk.next(id)
        #expect(!desk.isNotSaved)
        #expect(runStore.saved.first?.run.position == 2)
    }
}
