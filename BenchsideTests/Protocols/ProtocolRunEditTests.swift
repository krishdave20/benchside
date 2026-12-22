import Foundation
import Testing

@testable import Benchside

@Suite struct ProtocolRunEditTests {
    private typealias F = ProtocolFixtures

    @Test func aRunKeepsTheVersionItStartedWith() throws {
        var saved = try F.saved()
        let run = try ProtocolRun(of: saved, at: F.start)
        try saved.edit { $0.steps[0].name = "Changed" }
        #expect(run.startedVersion == 1)
        #expect(run.names == ["Step A", "Step B", "Step C"])
    }

    @Test func aChangeIsRecordedAndStaysInTheRun() throws {
        let saved = try F.saved()
        var run = try ProtocolRun(of: saved, at: F.start)
        let before = run.steps[1].step
        try run.change(run.steps[1].id, reason: "slow", at: F.at(10)) { $0.timer = F.minutes(7) }
        #expect(run.steps[1].step.timer == F.minutes(7))
        #expect(run.steps[1].planned == before)
        #expect(run.original == saved.content)
        #expect(
            run.changes.map(\.kind)
                == [.changed(step: run.steps[1].id, from: before, to: run.steps[1].step, reason: "slow")])
        #expect(run.hasEdits)
    }

    @Test func aChangeToTheSameThingIsNotRecorded() throws {
        var run = try F.run()
        try run.change(run.steps[1].id, at: F.at(10)) { $0.name = "Step B" }
        #expect(run.changes.isEmpty)
        #expect(!run.hasEdits)
    }

    @Test func doneStepsCannotBeEdited() throws {
        var run = try F.run()
        try run.next(at: F.at(10))
        let before = run
        let done = run.steps[0].id
        let last = run.steps[2].id
        #expect(throws: ProtocolRun.Problem.alreadySettled) {
            try run.change(done, at: F.at(20)) { $0.name = "Other" }
        }
        #expect(throws: ProtocolRun.Problem.alreadySettled) { try run.move(done, before: nil, at: F.at(20)) }
        #expect(throws: ProtocolRun.Problem.alreadySettled) { try run.move(last, before: done, at: F.at(20)) }
        #expect(throws: ProtocolRun.Problem.alreadySettled) {
            try run.add(ProtocolStep(name: "Extra"), before: done, at: F.at(20))
        }
        #expect(run == before)
    }

    @Test func badEditsAreRefused() throws {
        var run = try F.run()
        let before = run
        let id = run.steps[1].id
        #expect(throws: ProtocolRun.Problem.badStep(.noName)) { try run.change(id, at: F.at(1)) { $0.name = "" } }
        #expect(throws: ProtocolRun.Problem.badStep(.badTimer(.badDuration))) {
            try run.change(id, at: F.at(1)) { $0.timer = F.minutes(-1) }
        }
        #expect(throws: ProtocolRun.Problem.differentStep) {
            try run.change(id, at: F.at(1)) { $0 = ProtocolStep(name: "Other") }
        }
        #expect(throws: ProtocolRun.Problem.differentStep) {
            try run.add(before.steps[0].step, before: nil, at: F.at(1))
        }
        #expect(throws: ProtocolRun.Problem.unknownStep) {
            try run.change(UUID(), at: F.at(1)) { $0.name = "Other" }
        }
        #expect(run == before)
    }

    @Test func stepsCanBeAddedAndMovedAhead() throws {
        var run = try F.run()
        try run.next(at: F.at(10))
        try run.add(ProtocolStep(name: "Extra"), before: run.steps[2].id, at: F.at(20))
        #expect(run.names == ["Step A", "Step B", "Extra", "Step C"])
        #expect(run.steps[2].planned == nil)
        try run.move(run.steps[3].id, before: run.steps[1].id, at: F.at(30))
        #expect(run.names == ["Step A", "Step C", "Step B", "Extra"])
        #expect(run.current?.step.name == "Step C")
        try run.move(run.steps[1].id, before: nil, at: F.at(40))
        #expect(run.names == ["Step A", "Step B", "Extra", "Step C"])
        #expect(run.changes.map(\.at) == [F.at(20), F.at(30), F.at(40)])
    }

    @Test func aMoveToTheSamePlaceIsNotRecorded() throws {
        var run = try F.run()
        try run.move(run.steps[0].id, before: run.steps[1].id, at: F.at(1))
        try run.move(run.steps[0].id, before: run.steps[0].id, at: F.at(1))
        try run.move(run.steps[2].id, before: nil, at: F.at(1))
        #expect(run.changes.isEmpty)
    }

    @Test func aStepAddedAfterTheLastOneIsCurrent() throws {
        var run = try F.run(["Step A"])
        try run.next(at: F.at(10))
        try run.add(ProtocolStep(name: "Extra"), before: nil, at: F.at(20))
        #expect(run.current?.step.name == "Extra")
    }

    // MARK: Saving edits

    @Test func savingIsAChoiceAndMakesANewVersion() throws {
        var saved = try F.saved()
        var run = try ProtocolRun(of: saved, at: F.start)
        try run.change(run.steps[1].id, at: F.at(10)) { $0.timer = F.minutes(7) }
        try run.add(ProtocolStep(name: "Extra"), before: nil, at: F.at(20))
        #expect(saved.version == 1)
        #expect(saved.content.steps.count == 3)
        try run.saveEdits(to: &saved)
        #expect(saved.version == 2)
        #expect(saved.content.steps.map(\.name) == ["Step A", "Step B", "Step C", "Extra"])
        #expect(saved.content.steps[1].timer == F.minutes(7))
        #expect(run.startedVersion == 1)
    }

    @Test func repeatsSkipsAndNotesAreNotEdits() throws {
        var run = try F.run()
        try run.note("Cloudy", at: F.at(5))
        try run.redo(reason: "dropped", at: F.at(10))
        try run.skip(reason: "enough", at: F.at(20))
        #expect(!run.hasEdits)
        #expect(run.editedContent == run.original)
    }

    @Test func aChangeMadeOnARepeatCountsForTheStep() throws {
        var run = try F.run()
        try run.next(at: F.at(10))
        try run.back()
        try run.redo(at: F.at(20))
        try run.change(run.steps[1].id, at: F.at(30)) { $0.timer = F.minutes(9) }
        #expect(run.steps[0].step.timer == nil)
        #expect(run.editedContent.steps.map(\.name) == ["Step A", "Step B", "Step C"])
        #expect(run.editedContent.steps[0].timer == F.minutes(9))
    }

    @Test func savingNeverOverwritesANewerVersion() throws {
        var saved = try F.saved()
        var run = try ProtocolRun(of: saved, at: F.start)
        try run.change(run.steps[1].id, at: F.at(10)) { $0.name = "Mine" }
        try saved.edit { $0.steps[2].name = "Theirs" }
        let before = saved
        #expect(throws: ProtocolRun.Problem.protocolChanged(version: 2)) { try run.saveEdits(to: &saved) }
        #expect(saved == before)
        let copy = try run.copyWithEdits(named: "Copy")
        #expect(copy.id != saved.id)
        #expect(copy.content.steps.map(\.name) == ["Step A", "Mine", "Step C"])
    }

    @Test func editsCanBeSavedMoreThanOnce() throws {
        var saved = try F.saved()
        var run = try ProtocolRun(of: saved, at: F.start)
        try run.change(run.steps[1].id, at: F.at(10)) { $0.name = "First" }
        try run.saveEdits(to: &saved)
        try run.change(run.steps[2].id, at: F.at(20)) { $0.name = "Second" }
        try run.saveEdits(to: &saved)
        #expect(saved.version == 3)
        #expect(saved.content.steps.map(\.name) == ["Step A", "First", "Second"])
    }

    @Test func editsGoOnlyToTheirOwnProtocol() throws {
        var other = try F.saved()
        var run = try F.run()
        #expect(throws: ProtocolRun.Problem.differentProtocol) { try run.saveEdits(to: &other) }
    }
}
