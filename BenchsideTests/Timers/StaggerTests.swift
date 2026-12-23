import Foundation
import Testing

@testable import Benchside

@Suite struct StaggerTests {
    private typealias F = TimerFixtures

    @Test func startsAndStopsAreAGapApart() {
        let stagger = Stagger(samples: 3, each: 300, gap: 30)
        #expect(stagger.moments.map(\.at) == [0, 30, 60, 300, 330, 360])
        #expect(stagger.moments.map(\.signals) == [[.start(1)], [.start(2)], [.start(3)], [.stop(1)], [.stop(2)], [.stop(3)]])
        #expect(stagger.collisions.isEmpty)
        #expect(stagger.end == 360)
    }

    @Test func aStopAndAStartAtOnceAreOneMoment() {
        let stagger = Stagger(samples: 3, each: 60, gap: 30)
        #expect(stagger.moments.map(\.at) == [0, 30, 60, 90, 120])
        #expect(stagger.moments[2].signals == [.stop(1), .start(3)])
        #expect(stagger.collisions == [.init(first: .stop(1), second: .start(3), apart: 0)])
        #expect(stagger.mostWithoutCollision == 2)
    }

    @Test func lessThanAGapIsACollision() {
        let stagger = Stagger(samples: 3, each: 70, gap: 30)
        #expect(stagger.collisions == [
            .init(first: .start(3), second: .stop(1), apart: 10),
        ])
        // Four: the last start falls between two stops.
        #expect(Stagger(samples: 4, each: 70, gap: 30).collisions.map(\.apart) == [10, 20, 10])
    }

    @Test(arguments: [(600, 30), (605, 30), (61, 30), (90, 45)])
    func whatItOffersReallyFitsAndOneMoreDoesNot(each: Int, gap: Int) throws {
        let most = try #require(Stagger(samples: 2, each: each, gap: gap).mostWithoutCollision)
        #expect(Stagger(samples: most, each: each, gap: gap).collisions.isEmpty)
        if most < Stagger.sampleRange.upperBound {
            #expect(!Stagger(samples: most + 1, each: each, gap: gap).collisions.isEmpty)
        }
    }

    @Test func aGapLongerThanHalfTheTimeFitsNone() {
        #expect(Stagger(samples: 2, each: 50, gap: 30).mostWithoutCollision == nil)
    }

    @Test func everySampleGetsExactlyItsTime() throws {
        for (each, gap) in [(300, 30), (60, 30), (70, 30), (7, 5)] {
            let moments = Stagger(samples: 5, each: each, gap: gap).moments
            for sample in 1...5 {
                let start = try #require(moments.first { $0.signals.contains(.start(sample)) })
                let stop = try #require(moments.first { $0.signals.contains(.stop(sample)) })
                #expect(stop.at - start.at == each)
            }
        }
    }

    @Test func theAlertsComeAtTheMoments() throws {
        let stagger = Stagger(samples: 2, each: 100, gap: 40)
        let run = try F.run(stagger.program { signals in signals.map { "\($0)" }.joined() })
        #expect(run.place(at: F.at(1))?.step.name == "start(1)")
        #expect(run.nextStepName(at: F.at(1)) == "start(2)")
        let alerts = run.upcomingAlerts(after: F.start)
        #expect(alerts.map { $0.date.timeIntervalSince(F.start).rounded() } == [40, 100, 140])
        #expect(alerts.last?.kind == .finished)
        // It then waits on the last stop until it is cleared.
        #expect(run.phase(at: F.at(141)) == .holding)
        #expect(run.place(at: F.at(141))?.step.name == "stop(2)")
        #expect(run.isOnlyWaitingToBeCleared(at: F.at(141)) && !run.isOnlyWaitingToBeCleared(at: F.at(139)))
        #expect(run.nextStepName(at: F.at(141)) == nil)
    }

    @Test func mostSamplesStillFitInTheAlerts() throws {
        let run = try F.run(Stagger(samples: 99, each: 901, gap: 7).program { _ in "x" })
        #expect(AlertPlan(runs: [run], after: F.start, limit: AlertPlan.systemLimit - 1).leftOut == 0)
    }

    @Test func numbersOutOfRangeAreBroughtIn() {
        let stagger = Stagger(samples: 0, each: 0, gap: 0)
        #expect(stagger.samples == 2 && stagger.each == 1 && stagger.gap == 5)
    }
}
