import Foundation
import Testing

@testable import Benchside

@Suite struct BenchBreakTests {
    private typealias F = ProtocolFixtures

    private func run(_ name: String, _ program: TimerProgram) throws -> TimerRun {
        try TimerRun(name: name, program: program, start: F.start)
    }

    private func look(_ runs: TimerRun..., planned: [BenchBreak.Planned] = [], at seconds: Double = 0) -> BenchBreak {
        BenchBreak(timers: TimerSet(runs: runs), planned: planned, at: F.at(seconds))
    }

    private func step(_ minutes: Double?, _ degrees: Double? = nil) -> TimerProgram.Step {
        .init(temperature: degrees.map { Temperature($0, .celsius) }, duration: minutes.map { TimeSpan($0, .minutes) })
    }

    @Test func nothingToCount() { #expect(look().isEmpty) }

    @Test func theSoonestTimerComesFirst() throws {
        let slow = try run("Oven", F.minutes(40))
        let fast = try run("Kettle", F.minutes(5))
        let look = look(slow, fast, at: 60)
        #expect(look.next?.date == F.at(300))
        #expect(look.coming.map(\.date) == [F.at(300), F.at(2400)])
    }

    @Test func aTimerThatIsDoneNeedsSomeoneNow() throws {
        let done = try run("Kettle", F.minutes(5))
        let slow = try run("Oven", F.minutes(40))
        let look = look(done, slow, at: 301)
        #expect(look.now == [.timer(done.id, name: "Kettle")])
        #expect(look.next == nil)
        #expect(look.coming.count == 1)
    }

    @Test func aPausedTimerIsNamedAndNotCounted() throws {
        var paused = try run("Kettle", F.minutes(5))
        paused.pause(at: F.at(10))
        let look = look(paused, at: 60)
        #expect(look.uncounted == [.timer(paused.id, name: "Kettle")])
        #expect(look.coming.isEmpty)
    }

    @Test func aProgramOfStepsCallsBackAtTheNextStep() throws {
        let steps = try run("Bread", TimerProgram(stages: [.init(steps: [step(10), step(20)], repeats: 1)]))
        #expect(steps.nextNeed(at: F.at(60)) == F.at(600))
        #expect(steps.nextNeed(at: F.at(660)) == F.at(1800))
    }

    @Test func aCyclingMachineIsLeftAloneUntilItsHold() throws {
        let program = TimerProgram(stages: [
            .init(steps: [step(1, 50)], repeats: 1), .init(steps: [step(1, 40), step(2, 60)], repeats: 3),
            .init(steps: [step(nil, 10)], repeats: 1),
        ])
        let machine = try run("Mixer", program)
        #expect(machine.nextNeed(at: F.at(90)) == F.at(600))
        #expect(look(machine).next?.isEstimate == true)
        #expect(look(machine, at: 700).now.count == 1)
    }

    @Test func stagesAtSetTemperaturesWithoutCyclesStillCallBack() throws {
        let program = TimerProgram(stages: [.init(steps: [step(10, 40), step(20, 60)], repeats: 1)])
        #expect(try run("Oven", program).nextNeed(at: F.start) == F.at(600))
    }

    @Test func aTimerInThePlanIsListedOnce() throws {
        let timer = try run("Steep", F.minutes(5))
        let pour = BenchBreak.Reason.step("Pour", of: "Tea")
        let look = look(timer, planned: [.init(reason: pour, moment: .after(timer.id))])
        #expect(look.coming == [.init(reason: pour, date: F.at(300), isEstimate: false)])
    }

    @Test func workInHandComesBeforeAnyWait() throws {
        let timer = try run("Oven", F.minutes(40))
        let look = look(timer, planned: [.init(reason: .step("Stir", of: "Soup"), moment: .now)])
        #expect(look.now == [.step("Stir", of: "Soup")])
        #expect(look.next == nil)
    }
}
