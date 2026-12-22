import Foundation
import Testing

@testable import Benchside

@Suite struct TimerRunTests {
    private typealias F = TimerFixtures

    private func close(_ a: Double?, _ b: Double) -> Bool { a.map { abs($0 - b) < 0.001 } ?? false }
    private func left(_ run: TimerRun, _ seconds: Double) -> Double? {
        run.timeLeftInStep(at: F.at(seconds))?.value(in: .seconds)
    }
    private func finish(_ run: TimerRun, _ seconds: Double) -> Double? {
        run.estimatedFinish(at: F.at(seconds))?.timeIntervalSince(F.start)
    }

    // MARK: Where a run is

    @Test func aSingleTimerCountsDown() throws {
        let run = try F.single(600)
        #expect(run.phase(at: F.start) == .running)
        #expect(close(left(run, 0), 600))
        #expect(close(left(run, 599), 1))
        #expect(close(finish(run, 100), 600))
        #expect(run.phase(at: F.at(600)) == .finished)
        #expect(left(run, 600) == nil)
        #expect(close(finish(run, 9999), 600))
    }

    @Test(arguments: [
        (0.0, "Step one", 1), (59.9, "Step one", 1), (60, "Step two", 1), (70, "Step three", 1),
        (90, "Step two", 2), (149, "Step three", 3), (150, "Step four", 1), (180, "Step five", 1),
    ])
    func stepsFollowInOrder(seconds: Double, name: String, cycle: Int) throws {
        let place = try #require(try F.run().place(at: F.at(seconds)))
        #expect(place.step.name == name)
        #expect(place.cycle == cycle)
    }

    @Test func aDateBeforeTheStartReadsAsTheStart() throws {
        #expect(close(left(try F.run(), -50), 60))
    }

    @Test func aFinalHoldDoesNotHideTheFinish() throws {
        let run = try F.run()
        #expect(close(finish(run, 0), 180))
        #expect(run.phase(at: F.at(5000)) == .holding)
        #expect(close(finish(run, 5000), 180))
    }

    @Test func aHoldInTheMiddleMeansNoFinishYet() throws {
        var run = try F.run(F.heldInTheMiddle)
        #expect(finish(run, 0) == nil)
        #expect(run.phase(at: F.at(500)) == .holding)
        let skipped = run.skip(at: F.at(500))
        #expect(skipped)
        #expect(close(finish(run, 500), 530))
    }

    @Test func aProgramWithTemperaturesIsAnEstimate() throws {
        var heated = F.cycled
        #expect(try F.run(heated).finishIsEstimate == false)
        heated.stages[0].steps[0].temperature = Temperature(50, .celsius)
        #expect(try F.run(heated).finishIsEstimate)
    }

    @Test func unusableProgramsAreRefused() {
        #expect(throws: TimerRun.Problem.noSteps) { try F.run(TimerProgram(stages: [])) }
        #expect(throws: TimerRun.Problem.noSteps) {
            try F.run(TimerProgram(stages: [.init(steps: [], repeats: 2)]))
        }
        #expect(throws: TimerRun.Problem.badRepeats) {
            try F.run(TimerProgram(stages: [.init(steps: [F.step("Step one", 5)], repeats: 0)]))
        }
        #expect(throws: TimerRun.Problem.tooLong) {
            try F.run(TimerProgram(stages: [.init(steps: [F.step("Step one", 5)], repeats: .max)]))
        }
        for seconds in [0, -5, Double.nan, .infinity] {
            #expect(throws: TimerRun.Problem.badDuration) { try F.single(seconds) }
        }
    }

    // MARK: Changes

    @Test func aPauseStopsTheClock() throws {
        var run = try F.run()
        let paused = run.pause(at: F.at(20))
        #expect(paused)
        #expect(run.phase(at: F.at(5000)) == .paused)
        #expect(close(left(run, 5000), 40))
        #expect(close(finish(run, 100), 260))
        let pausedAgain = run.pause(at: F.at(30))
        #expect(!pausedAgain)
        let resumed = run.resume(at: F.at(100))
        #expect(resumed)
        #expect(close(left(run, 110), 30))
        #expect(close(finish(run, 110), 260))
        let resumedAgain = run.resume(at: F.at(120))
        #expect(!resumedAgain)
    }

    @Test func skipStartsTheNextStepNow() throws {
        var run = try F.run()
        run.skip(at: F.at(15))
        #expect(run.place(at: F.at(15))?.step.name == "Step two")
        #expect(close(left(run, 15), 10))
        #expect(close(finish(run, 15), 135))
    }

    @Test func skippingTheLastStepFinishes() throws {
        var run = try F.single(600)
        run.pause(at: F.at(5))
        run.skip(at: F.at(10))
        #expect(run.phase(at: F.at(10)) == .finished)
        #expect(close(finish(run, 50), 10))
        let changed = [run.skip(at: F.at(20)), run.pause(at: F.at(20)), run.resume(at: F.at(20))]
        #expect(changed == [false, false, false])
    }

    @Test func skipWhilePausedStaysPaused() throws {
        var run = try F.run()
        run.pause(at: F.at(5))
        run.skip(at: F.at(10))
        #expect(run.phase(at: F.at(90)) == .paused)
        #expect(close(left(run, 90), 10))
    }

    @Test func backStartsThePreviousStepAgain() throws {
        var run = try F.run()
        run.back(at: F.at(95))
        let place = try #require(run.place(at: F.at(95)))
        #expect(place.step.name == "Step three")
        #expect(place.cycle == 1)
        #expect(close(left(run, 95), 20))
    }

    @Test func backOnTheFirstStepRestartsIt() throws {
        var run = try F.run()
        run.back(at: F.at(30))
        #expect(close(left(run, 30), 60))
    }

    @Test func backAfterTheEndRunsTheLastStepAgain() throws {
        var run = try F.single(60)
        run.back(at: F.at(100))
        #expect(run.phase(at: F.at(100)) == .running)
        #expect(close(finish(run, 100), 160))
    }

    // MARK: Matching the machine

    @Test func resyncMovesToTheStartOfACycle() throws {
        var run = try F.run()
        let moved = run.resync(toCycle: 3, at: F.at(95))
        #expect(moved)
        let place = try #require(run.place(at: F.at(95)))
        #expect(place.step.name == "Step two")
        #expect(place.cycle == 3)
        #expect(close(finish(run, 95), 155))
    }

    @Test func resyncWorksWhenTheAppHasRunAhead() throws {
        var run = try F.run()
        let moved = run.resync(toCycle: 2, at: F.at(170))
        #expect(moved)
        #expect(run.place(at: F.at(170))?.cycle == 2)
    }

    @Test func resyncRefusesACycleThatIsNotThere() throws {
        let untouched = try F.run()
        var run = untouched
        for cycle in [0, 4, -1] {
            let moved = run.resync(toCycle: cycle, at: F.at(95))
            #expect(!moved)
        }
        #expect(run == untouched)
        var single = try F.single(60)
        let moved = single.resync(toCycle: 1, at: F.at(5))
        #expect(!moved)
    }

    @Test func resyncDoesNotGuessBetweenTwoCycledStages() throws {
        let stage = TimerProgram.Stage(steps: [F.step("Step two", 10)], repeats: 3)
        let gap = TimerProgram.Stage(steps: [F.step("Step one", 60)], repeats: 1)
        var run = try F.run(TimerProgram(stages: [gap, stage, stage]))
        let before = run.resync(toCycle: 2, at: F.at(5))
        #expect(!before)
        let inside = run.resync(toCycle: 1, at: F.at(105))
        #expect(inside)
        #expect(run.place(at: F.at(105))?.stage == 2)
    }

    @Test func aRunSurvivesSaving() throws {
        var run = try F.run()
        run.pause(at: F.at(20))
        let copy = try JSONDecoder().decode(TimerRun.self, from: JSONEncoder().encode(run))
        #expect(copy.place(at: F.at(500)) == run.place(at: F.at(500)))
        #expect(copy.phase(at: F.at(500)) == .paused)
    }
}
