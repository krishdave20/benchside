import Foundation
import Testing

@testable import Benchside

@Suite struct DayPlannerTests {
    private typealias P = DayPlanner

    /// "h5 w30" is 5 minutes of hands-on work and then a 30 minute wait.
    private func job(_ text: String, earliest: Int = 0, underWay: Bool = false) -> P.Job {
        let blocks = text.split(separator: " ").map { part in
            P.Block(step: UUID(), name: String(part), seconds: Int(part.dropFirst())! * 60, isHandsOn: part.first == "h")
        }
        return P.Job(id: UUID(), blocks: blocks, earliest: earliest * 60, isUnderWay: underWay)
    }

    private func minutes(_ plan: P.Plan, _ job: P.Job) -> [Int] { plan.blocks(of: job.id).map { $0.start / 60 } }

    private func isDoubleBooked(_ plan: P.Plan) -> Bool {
        var busy = plan.placed.filter { $0.block.isHandsOn && $0.block.seconds > 0 }.map { $0.start..<$0.end }
        if let lunch = plan.lunch { busy.append(lunch) }
        return busy.enumerated().contains { index, one in busy.dropFirst(index + 1).contains { $0.overlaps(one) } }
    }

    @Test func oneProtocolStartsAtOnce() {
        let one = job("h5 w30 h10")
        let plan = P.plan([one], lunch: nil)
        #expect(minutes(plan, one) == [0, 5, 35])
        #expect(plan.end == 45 * 60)
    }

    @Test func aSecondOneFitsInTheWait() {
        let (one, two) = (job("h5 w30 h10"), job("h10 w60 h5"))
        let plan = P.plan([one, two], lunch: nil)
        #expect(minutes(plan, one) == [0, 5, 35])
        #expect(minutes(plan, two) == [5, 15, 75])
        #expect(!isDoubleBooked(plan))
    }

    @Test func waitsAreNeverMadeLonger() {
        // Starting at 5 would put the second hands-on step at 35, on top of the first job's.
        let (one, two) = (job("h5 w30 h10"), job("h5 w25 h5"))
        let plan = P.plan([one, two], lunch: nil)
        #expect(minutes(plan, two) == [15, 20, 45])
        #expect(plan.placed.allSatisfy { $0.overrun == 0 })
        #expect(!isDoubleBooked(plan))
    }

    @Test func handsStayFreeAtLunchAndWaitsDoNot() {
        let (one, two) = (job("h10 w60 h10"), job("h30"))
        let plan = P.plan([one, two], lunch: (20 * 60)..<(50 * 60))
        #expect(minutes(plan, one) == [0, 10, 70])
        #expect(minutes(plan, two) == [80])
        #expect(!isDoubleBooked(plan))
    }

    @Test func theRestIsPlannedAroundOneThatWasMoved() {
        let (one, two) = (job("h30"), job("h30", earliest: 10))
        let plan = P.plan([one, two], lunch: nil)
        #expect(minutes(plan, two) == [10])
        #expect(minutes(plan, one) == [40])
    }

    @Test func aMoveOntoBusyTimeTakesTheNextGap() {
        let (one, two) = (job("h20", underWay: true), job("h30", earliest: 10))
        #expect(minutes(P.plan([one, two], lunch: nil), two) == [20])
    }

    @Test func oneUnderWayIsNotMoved() {
        let (one, two) = (job("h30"), job("w10 h5", underWay: true))
        let plan = P.plan([one, two], lunch: nil)
        #expect(minutes(plan, two) == [0, 10])
        #expect(minutes(plan, one) == [15])
    }

    @Test func twoUnderWaySayHowLongTheWaitRunsOver() {
        let (one, two) = (job("w10 h10", underWay: true), job("w12 h5 w5", underWay: true))
        let plan = P.plan([one, two], lunch: nil)
        #expect(minutes(plan, two) == [0, 20, 25])
        #expect(plan.blocks(of: two.id).map(\.overrun) == [0, 8 * 60, 0])
        #expect(!isDoubleBooked(plan))
    }

    @Test func lunchWaitsForTheStepInHand() {
        let one = job("h10 h5", underWay: true)
        let plan = P.plan([one], lunch: 300..<1200)
        #expect(plan.lunch == 600..<1500)
        #expect(minutes(plan, one) == [0, 25])
    }

    @Test func stepsInARowAreOneLine() {
        let (one, two) = (job("h5 h5 w10 h5"), job("h5"))
        let groups = P.plan([one, two], lunch: nil).handsOn
        #expect(groups.map(\.count) == [2, 1, 1])
        #expect(groups.map { $0[0].start / 60 } == [0, 10, 20])
    }

    @Test func stepsOfNoLengthKeepTheirPlace() {
        let one = job("h0 w0 h5 h0")
        #expect(P.plan([one], lunch: nil).placed.map(\.block.name) == ["h0", "w0", "h5", "h0"])
    }

    @Test func nothingToPlan() {
        #expect(P.plan([], lunch: nil).end == 0)
        #expect(P.plan([job("")], lunch: nil).placed.isEmpty)
    }

    /// Many made-up days, always the same ones, checked against the promises on the screen.
    @Test func handsAreNeverDoubleBooked() {
        var seed: UInt64 = 7
        func roll(_ limit: Int) -> Int {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((seed >> 33) % UInt64(limit))
        }
        for _ in 0..<300 {
            let jobs = (0..<(1 + roll(5))).map { _ in
                job((0..<(1 + roll(6))).map { _ in "\(roll(2) == 0 ? "h" : "w")\(roll(40))" }.joined(separator: " "),
                    earliest: roll(3) == 0 ? roll(200) : 0, underWay: roll(4) == 0)
            }
            let lunchStart = roll(200) * 60
            let plan = P.plan(jobs, lunch: roll(2) == 0 ? lunchStart..<(lunchStart + 1800) : nil)
            #expect(!isDoubleBooked(plan))
            #expect(plan.placed.count == jobs.reduce(0) { $0 + $1.blocks.count })
            for job in jobs {
                let placed = plan.blocks(of: job.id)
                #expect(placed.map(\.block) == job.blocks)
                #expect((placed.first?.start ?? 0) >= job.earliest || job.isUnderWay)
                // Each step follows the one before, and late only if the job was under way.
                for (before, after) in zip(placed, placed.dropFirst()) { #expect(after.start == before.end + after.overrun) }
                if !job.isUnderWay { #expect(placed.allSatisfy { $0.overrun == 0 }) }
            }
        }
    }
}
