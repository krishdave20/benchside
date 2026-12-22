import Foundation
import Testing

@testable import Benchside

@Suite struct AlertPlanTests {
    private typealias F = TimerFixtures

    private func seconds(_ alerts: [TimerAlert]) -> [Int] {
        alerts.map { Int($0.date.timeIntervalSince(F.start).rounded()) }
    }

    /// 60 s, then `cycles` cycles of 10 + 20 s.
    private func long(_ cycles: Int) throws -> TimerRun {
        try F.run(TimerProgram(stages: [
            .init(steps: [F.step("Step one", 60)], repeats: 1),
            .init(steps: [F.step("Step two", 10), F.step("Step three", 20)], repeats: cycles),
        ]))
    }

    // MARK: One timer

    @Test func aSingleTimerHasOneAlert() throws {
        let run = try F.single(600)
        let alerts = run.upcomingAlerts(after: F.start)
        #expect(seconds(alerts) == [600])
        #expect(alerts.first?.kind == .finished)
        #expect(alerts.first?.timer == run.id)
        #expect(run.upcomingAlerts(after: F.at(600)).isEmpty)
    }

    @Test func everyChangeOfStepHasAnAlert() throws {
        let alerts = try F.run().upcomingAlerts(after: F.start)
        #expect(seconds(alerts) == [60, 70, 90, 100, 120, 130, 150, 180])
        #expect(alerts.map(\.isFinal) == [false, false, false, false, false, false, false, true])
        guard case .cycle(let place) = alerts[2].kind else { Issue.record("not a cycle"); return }
        #expect(place.cycle == 2)
        #expect(alerts.last?.kind == .finished)
    }

    @Test func alertsAlreadyPastAreGone() throws {
        #expect(seconds(try F.run().upcomingAlerts(after: F.at(120))) == [130, 150, 180])
    }

    @Test func aHoldIsTheLastAlertUntilSomeoneMovesOn() throws {
        var run = try F.run(F.heldInTheMiddle)
        let alerts = run.upcomingAlerts(after: F.start)
        #expect(seconds(alerts) == [60])
        #expect(alerts.first?.isFinal == true)
        guard case .hold = alerts.first?.kind else { Issue.record("not a hold"); return }
        run.skip(at: F.at(100))
        #expect(seconds(run.upcomingAlerts(after: F.at(100))) == [130])
    }

    @Test func aPausedTimerHasNoAlerts() throws {
        var run = try F.run()
        run.pause(at: F.at(20))
        #expect(run.upcomingAlerts(after: F.at(20)).isEmpty)
        run.resume(at: F.at(100))
        #expect(seconds(run.upcomingAlerts(after: F.at(100))).first == 140)
    }

    // MARK: Several timers

    @Test func everythingFitsUnderTheLimit() throws {
        let plan = AlertPlan(runs: [try F.run(), try F.single(75)], after: F.start)
        #expect(seconds(plan.scheduled) == [60, 70, 75, 90, 100, 120, 130, 150, 180])
        #expect(plan.leftOut == 0)
    }

    @Test func theFinalAlertsAlwaysStay() throws {
        // Each has 1 + 2 x 40 alerts: 40 cycle starts, 40 inner steps and the finish.
        let runs = [try long(40), try long(40), try F.single(100_000)]
        let plan = AlertPlan(runs: runs, after: F.start)
        #expect(plan.scheduled.count == 64)
        #expect(plan.leftOut == 163 - 64)
        #expect(plan.finalAlertsLeftOut == 0)
        for run in runs {
            #expect(plan.scheduled.contains { $0.timer == run.id && $0.isFinal })
        }
        #expect(plan.leftOutByTimer[runs[0].id, default: 0] + plan.leftOutByTimer[runs[1].id, default: 0] == 99)
        #expect(plan.leftOutByTimer[runs[2].id] == nil)
        #expect(plan.scheduled.map(\.date) == plan.scheduled.map(\.date).sorted())
    }

    @Test func cycleStartsComeBeforeStepsInsideACycle() throws {
        let plan = AlertPlan(runs: [try long(40)], after: F.start, limit: 45)
        let inner = plan.scheduled.filter { if case .step = $0.kind { true } else { false } }
        let cycles = plan.scheduled.filter { if case .cycle = $0.kind { true } else { false } }
        #expect(cycles.count == 40)
        #expect(seconds(inner) == [70, 100, 130, 160])
        #expect(plan.leftOut == 36)
    }

    @Test func aLaterPlanReachesFurther() throws {
        let run = try long(100)
        let first = AlertPlan(runs: [run], after: F.start)
        let later = AlertPlan(runs: [run], after: F.at(1500))
        #expect(later.leftOut < first.leftOut)
        #expect(later.scheduled.allSatisfy { $0.date > F.at(1500) })
    }

    @Test func moreTimersThanRoomIsReported() throws {
        let runs = try [30.0, 10, 20].map { try F.single($0) }
        let plan = AlertPlan(runs: runs, after: F.start, limit: 2)
        #expect(seconds(plan.scheduled) == [10, 20])
        #expect(plan.leftOut == 1)
        #expect(plan.finalAlertsLeftOut == 1)
        #expect(AlertPlan(runs: runs, after: F.start, limit: -1).scheduled.isEmpty)
    }
}
