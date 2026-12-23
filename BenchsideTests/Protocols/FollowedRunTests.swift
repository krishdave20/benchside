import Foundation
import Testing

@testable import Benchside

@Suite struct FollowedRunTests {
    private typealias F = ProtocolFixtures

    @Test func aRepeatKeepsTheNumberOfItsStep() throws {
        var run = try F.run()
        try run.next(at: F.at(10))
        try run.redo(at: F.at(20))
        let current = try #require(run.current)
        #expect(current.isRepeat)
        #expect(run.number(of: current) == 2)
        #expect(run.stepCount == 3)
        try run.next(at: F.at(30))
        #expect(run.current.map(run.number) == 3)
    }

    @Test func theTallyCountsEachStepOnce() throws {
        var run = try F.run()
        try run.next(at: F.at(10))
        try run.redo(at: F.at(20))
        try run.next(at: F.at(30))
        #expect(run.tally == .init(done: 2, skipped: 0, notReached: 1))
        try run.skip(at: F.at(40))
        #expect(run.tally == .init(done: 2, skipped: 1, notReached: 0))
    }

    @Test func onlyTheLastSettledStepCanBeReopened() throws {
        var run = try F.run()
        #expect(!run.canReopen)
        try run.next(at: F.at(10))
        try run.next(at: F.at(20))
        #expect(!run.canReopen)
        try run.back()
        #expect(run.canReopen)
        try run.back()
        #expect(!run.canReopen)
        try run.next(at: F.at(30))
        try run.reopenLast(at: F.at(40))
        #expect(run.current?.step.name == "Step B")
        #expect(run.current?.isSettled == false)
        #expect(!run.canReopen)
    }

    @Test func aStoppedAttemptCannotBeReopened() throws {
        var run = try F.run()
        try run.redo(at: F.at(10))
        try run.back()
        #expect(!run.canReopen)
    }

    @Test func notesBelongToTheStepOnScreen() throws {
        var run = try F.run()
        #expect(!run.hasNotes)
        let first = try #require(run.current?.id)
        try run.note("One", at: F.at(5))
        try run.next(at: F.at(10))
        try run.note("Two", at: F.at(15))
        #expect(run.notes(on: first) == ["One"])
        #expect(run.hasNotes)
    }

    @Test func aRunReadsBackWithItsTimers() throws {
        var item = FollowedRun(run: try F.run())
        try item.run.next(at: F.at(10))
        item.timers[item.run.steps[0].id] = UUID()
        let data = try JSONEncoder().encode(item)
        #expect(try JSONDecoder().decode(FollowedRun.self, from: data) == item)
    }
}
