import Foundation
import Testing

@testable import Benchside

@Suite struct ProtocolRunTests {
    private typealias F = ProtocolFixtures
    private typealias Outcome = RunStep.Outcome

    @Test func aRunNeedsSteps() throws {
        let empty = try F.saved([])
        #expect(throws: ProtocolRun.Problem.noSteps) { try ProtocolRun(of: empty, at: F.start) }
    }

    @Test func nextMarksTheStepDoneAndMovesOn() throws {
        var run = try F.run()
        #expect(run.current?.step.name == "Step A")
        #expect(run.upNext?.step.name == "Step B")
        try run.next(at: F.at(10))
        #expect(run.current?.step.name == "Step B")
        #expect(run.steps.map(\.outcome) == [.done(at: F.at(10)), .pending, .pending])
    }

    @Test func markDoneStaysOnTheStep() throws {
        var run = try F.run()
        try run.markDone(at: F.at(10))
        #expect(run.current?.step.name == "Step A")
        try run.next(at: F.at(20))
        #expect(run.current?.step.name == "Step B")
        // The time it was marked done stands.
        #expect(run.steps[0].outcome == .done(at: F.at(10)))
        #expect(run.steps[1].outcome == .pending)
    }

    @Test func skipKeepsTheReason() throws {
        var run = try F.run()
        try run.skip(reason: " not needed ", at: F.at(10))
        try run.skip(reason: "  ", at: F.at(20))
        #expect(run.steps[0].outcome == .skipped(reason: "not needed", at: F.at(10)))
        #expect(run.steps[1].outcome == .skipped(reason: nil, at: F.at(20)))
        #expect(run.current?.step.name == "Step C")
    }

    @Test func goingBackChangesNothing() throws {
        var run = try F.run()
        try run.next(at: F.at(10))
        try run.next(at: F.at(20))
        let steps = run.steps
        try run.back()
        try run.back()
        #expect(run.current?.step.name == "Step A")
        #expect(run.isLookingBack)
        #expect(throws: ProtocolRun.Problem.atFirstStep) { try run.back() }
        #expect(throws: ProtocolRun.Problem.alreadySettled) { try run.skip(at: F.at(30)) }
        #expect(throws: ProtocolRun.Problem.alreadySettled) { try run.markDone(at: F.at(30)) }
        try run.next(at: F.at(30))
        try run.next(at: F.at(40))
        #expect(run.steps == steps)
        #expect(run.current?.step.name == "Step C")
        #expect(!run.isLookingBack)
    }

    @Test func theLastStepLeavesNothingCurrent() throws {
        var run = try F.run(["Step A"])
        try run.next(at: F.at(10))
        #expect(run.current == nil)
        #expect(run.stepsLeft == 0)
        #expect(!run.isEnded)
        #expect(throws: ProtocolRun.Problem.noStepsLeft) { try run.next(at: F.at(20)) }
        try run.back()
        #expect(run.current?.step.name == "Step A")
    }

    @Test func endingEarlyLeavesStepsMarkedAsNotDone() throws {
        var run = try F.run()
        try run.next(at: F.at(10))
        try run.end(at: F.at(20))
        #expect(run.endedAt == F.at(20))
        #expect(run.stepsLeft == 2)
        let ended = run
        #expect(throws: ProtocolRun.Problem.ended) { try run.next(at: F.at(30)) }
        #expect(throws: ProtocolRun.Problem.ended) { try run.redo(at: F.at(30)) }
        #expect(throws: ProtocolRun.Problem.ended) { try run.note("Late", at: F.at(30)) }
        #expect(throws: ProtocolRun.Problem.ended) { try run.end(at: F.at(30)) }
        #expect(run == ended)
    }

    @Test func aWrongDoneCanBeReopenedOnTheRecord() throws {
        var run = try F.run()
        #expect(throws: ProtocolRun.Problem.nothingToReopen) { try run.reopenLast(at: F.at(5)) }
        try run.next(at: F.at(10))
        try run.reopenLast(at: F.at(15))
        #expect(run.current?.step.name == "Step A")
        #expect(run.steps[0].outcome == .pending)
        #expect(run.changes.map(\.kind) == [.reopened(step: run.steps[0].id, was: .done(at: F.at(10)))])
    }

    // MARK: Doing a step again

    @Test func redoingADoneStepAddsAnAttempt() throws {
        var run = try F.run()
        try run.next(at: F.at(10))
        try run.next(at: F.at(20))
        try run.back()
        try run.back()
        try run.redo(reason: "spilled", at: F.at(30))
        #expect(run.names == ["Step A", "Step B", "Step A", "Step C"])
        #expect(run.steps[0].outcome == .done(at: F.at(10)))
        #expect(run.current == run.steps[2])
        #expect(run.steps[2].isRepeat)
        #expect(run.steps[2].id != run.steps[0].id)
        #expect(
            run.changes.map(\.kind)
                == [.repeated(step: run.steps[0].id, as: run.steps[2].id, reason: "spilled")])
        try run.next(at: F.at(40))
        #expect(run.current?.step.name == "Step C")
    }

    @Test func redoingTheCurrentStepRecordsTheFailedAttempt() throws {
        var run = try F.run()
        try run.redo(reason: "dropped", at: F.at(10))
        #expect(run.names == ["Step A", "Step A", "Step B", "Step C"])
        #expect(run.steps[0].outcome == .stopped(reason: "dropped", at: F.at(10)))
        #expect(run.current == run.steps[1])
        #expect(throws: ProtocolRun.Problem.nothingToReopen) { try run.reopenLast(at: F.at(20)) }
    }

    @Test func aNoteGoesWithTheStepOnScreen() throws {
        var run = try F.run()
        try run.note(" Looks cloudy ", at: F.at(10))
        #expect(run.changes.map(\.kind) == [.noted(step: run.steps[0].id, "Looks cloudy")])
        #expect(throws: ProtocolRun.Problem.emptyNote) { try run.note(" ", at: F.at(20)) }
    }

    @Test func aRunSurvivesEncoding() throws {
        var run = try F.run()
        try run.next(at: F.at(10))
        try run.redo(reason: "again", at: F.at(20))
        try run.skip(reason: "enough", at: F.at(30))
        let decoded = try JSONDecoder().decode(ProtocolRun.self, from: JSONEncoder().encode(run))
        #expect(decoded == run)
    }
}
