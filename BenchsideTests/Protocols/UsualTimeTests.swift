import Foundation
import Testing

@testable import Benchside

@Suite struct UsualTimeTests {
    private typealias F = ProtocolFixtures
    private let steps = [ProtocolStep(name: "Boil"), ProtocolStep(name: "Pour")]

    /// A finished run that began on `day` and spent these minutes on its two steps.
    private func run(_ day: Int, _ first: Double, _ second: Double, _ edit: (inout ProtocolRun) throws -> Void = { _ in }) throws -> ProtocolRun {
        let start = Double(day) * 86_400
        var run = try ProtocolRun(of: BenchProtocol(ProtocolContent(name: "Tea", steps: steps)), at: F.at(start))
        try edit(&run)
        if run.stepsLeft == 2 { try run.next(at: F.at(start + first * 60)) }
        if run.stepsLeft == 1 { try run.next(at: F.at(start + (first + second) * 60)) }
        try run.end(at: F.at(start + 9000))
        return run
    }

    @Test func itTakesAFewRuns() throws {
        let runs = [try run(1, 5, 12), try run(2, 5, 15)]
        #expect(UsualTime.minutes(for: steps[1], in: runs) == nil)
        #expect(UsualTime.minutes(for: steps[1], in: runs + [try run(3, 5, 13.5)]) == 12...15)
        #expect(UsualTime.minutes(for: steps[0], in: runs + [try run(3, 5, 13.5)]) == 5...5)
    }

    @Test func itRoundsOutward() throws {
        let runs = [try run(1, 1, 12.9), try run(2, 1, 13.1), try run(3, 1, 13)]
        #expect(UsualTime.minutes(for: steps[1], in: runs) == 12...14)
        let quick = [try run(1, 0.1, 1), try run(2, 0.1, 1), try run(3, 0.2, 1)]
        #expect(UsualTime.minutes(for: steps[0], in: quick) == 1...1)
    }

    @Test func onlyTheLastFiveCount() throws {
        let runs = [try run(0, 1, 90)] + (try (1...5).map { try run($0, 1, 10) })
        #expect(UsualTime.minutes(for: steps[1], in: runs.shuffled()) == 10...10)
    }

    @Test func aRunThatSaysLittleIsLeftOut() throws {
        let good = [try run(1, 5, 10), try run(2, 5, 10)]
        let skipped = try run(3, 5, 10) { try $0.next(at: F.at(3 * 86_400 + 60)); try $0.skip(at: F.at(3 * 86_400 + 90)) }
        let reopened = try run(3, 5, 10) {
            try $0.next(at: F.at(3 * 86_400 + 60))
            try $0.reopenLast(at: F.at(3 * 86_400 + 70))
        }
        #expect(UsualTime.minutes(for: steps[1], in: good + [skipped]) == nil)
        #expect(UsualTime.minutes(for: steps[1], in: good + [reopened]) == nil)
        var renamed = steps[1]
        renamed.name = "Pour slowly"
        #expect(UsualTime.minutes(for: renamed, in: good + [try run(3, 5, 10)]) == nil)
        // Still going.
        let open = try ProtocolRun(of: BenchProtocol(ProtocolContent(name: "Tea", steps: steps)), at: F.at(0))
        #expect(UsualTime.minutes(for: steps[1], in: good + [open]) == nil)
    }
}
