import Foundation
import Testing

@testable import Benchside

@Suite struct PlanAroundMeetingsTests {
    private typealias P = DayPlanner

    /// "h5 w30" is 5 minutes of hands-on work and then a 30 minute wait.
    private func job(_ text: String, earliest: Int = 0, underWay: Bool = false) -> P.Job {
        let blocks = text.split(separator: " ").map { part in
            P.Block(step: UUID(), name: String(part), seconds: Int(part.dropFirst())! * 60, isHandsOn: part.first == "h")
        }
        return P.Job(id: UUID(), blocks: blocks, earliest: earliest * 60, isUnderWay: underWay)
    }

    private func range(_ from: Int, _ to: Int) -> Range<Int> { (from * 60)..<(to * 60) }

    private func plan(_ jobs: [P.Job], _ meetings: Range<Int>..., lunch: Range<Int>? = nil, latest: Int = .max) -> P.Plan {
        P.plan(jobs, lunch: lunch, meetings: .init(times: meetings, latestStart: { _ in latest }))
    }

    private func minutes(_ plan: P.Plan, _ job: P.Job) -> [Int] { plan.blocks(of: job.id).map { $0.start / 60 } }

    @Test func aWaitRunsThroughAMeeting() {
        let one = job("h10 w60 h5")
        let plan = plan([one], range(15, 60))
        #expect(minutes(plan, one) == [0, 10, 70])
        #expect(plan.clashes(with: range(15, 60)).isEmpty)
    }

    @Test func handsStayOutOfAMeeting() {
        let one = job("h10 w30 h5")
        // The last step would be at 40, in the meeting, so everything moves until it is at 60.
        #expect(minutes(plan([one], range(35, 60)), one) == [20, 30, 60])
        #expect(minutes(plan([one], range(5, 20)), one) == [20, 30, 60])
    }

    @Test func aTimerBetweenTwoWaitsDoesNotEndInAMeeting() {
        let one = job("w10 w10")
        #expect(minutes(plan([one], range(5, 15)), one) == [15, 25])
        // Ending when it is over is fine.
        #expect(minutes(plan([one], range(5, 10)), one) == [0, 10])
    }

    @Test func nothingIsStartedInAMeetingAndTheVeryLastWaitMayEndInOne() {
        let one = job("w30")
        #expect(minutes(plan([one], range(0, 20)), one) == [20])
        #expect(minutes(plan([one], range(25, 40)), one) == [0])
        #expect(plan([one], range(25, 40)).clashes(with: range(25, 40)).isEmpty)
    }

    @Test func somethingCanBeSetGoingRightBeforeAMeeting() {
        let one = job("h10 w60 h5")
        #expect(minutes(plan([one], range(10, 40)), one) == [0, 10, 70])
        #expect(plan([one], range(10, 40)).clashes(with: range(10, 40)).isEmpty)
    }

    @Test func aStepOfNoLengthCountsToo() {
        let one = job("w10 h0")
        #expect(minutes(plan([one], range(5, 15)), one) == [15, 25])
    }

    @Test func oneUnderWayPicksUpAfterTheMeeting() {
        let one = job("w10 h5 w10 w5", underWay: true)
        let meeting = range(5, 20)
        let plan = plan([one], meeting)
        #expect(minutes(plan, one) == [0, 20, 25, 35])
        #expect(plan.blocks(of: one.id).map(\.overrun) == [0, 600, 0, 0])
        #expect(plan.clashes(with: meeting, underWay: [one.id]).map(\.kind) == [.waitEnds])
    }

    @Test func theStepInHandGoesOnAndThePlanSaysSo() {
        let one = job("h10 h5", underWay: true)
        let meeting = range(5, 30)
        let plan = plan([one], meeting)
        #expect(minutes(plan, one) == [0, 30])
        #expect(plan.clashes(with: meeting, underWay: [one.id]).map(\.step) == ["h10"])
    }

    @Test func insteadOfTheMiddleOfTheNightThereIsAClash() {
        let one = job("h10 w30 h10")
        let meeting = range(20, 600)
        #expect(minutes(plan([one], meeting), one) == [600, 610, 640])
        let late = plan([one], meeting, latest: 300 * 60)
        #expect(minutes(late, one) == [0, 10, 40])
        #expect(late.clashes(with: meeting) == [.init(job: one.id, step: "h10", kind: .handsOn)])
        let waits = job("w10 w10")
        #expect(plan([waits], range(0, 15), latest: 0).clashes(with: range(0, 15)).map(\.kind) == [.waitEnds])
        #expect(plan([job("w30")], range(0, 15), latest: 0).clashes(with: range(0, 15)).map(\.kind) == [.begins])
    }

    @Test func theDayEndsAtMidnightWhenTheClocksChange() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        // 29 March 2026 has 23 hours, and 25 October has 25.
        for (month, day, hours) in [(3, 29, 23), (10, 25, 25), (6, 1, 24)] {
            let midnight = try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day)))
            let ten = try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 10)))
            let meeting = PlanMeeting(id: "a", title: "", start: ten, end: ten.addingTimeInterval(1800))
            let meetings = DayPlanner.Meetings([meeting], from: midnight, calendar: calendar)
            #expect(meetings.latestStart(0) == hours * 3600 - 1)
            #expect(meetings.times == [((hours - 14) * 3600)..<((hours - 14) * 3600 + 1800)])
        }
    }

    @Test func oneLeftOutDoesNotCount() {
        let start = ProtocolFixtures.start
        var meeting = PlanMeeting(id: "a", title: "", start: start.addingTimeInterval(0.5), end: start.addingTimeInterval(59.5))
        #expect(DayPlanner.Meetings([meeting], from: start).times == [0..<60])
        meeting.isLeftOut = true
        #expect(DayPlanner.Meetings([meeting], from: start).times.isEmpty)
    }

    /// Many made-up days, always the same ones: whatever lands in a meeting is reported, and nothing
    /// else changes about the promises of the plan.
    @Test func nothingLandsInAMeetingUnannounced() {
        var seed: UInt64 = 11
        func roll(_ limit: Int) -> Int {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((seed >> 33) % UInt64(limit))
        }
        for _ in 0..<300 {
            let jobs = (0..<(1 + roll(4))).map { _ in
                job((0..<(1 + roll(6))).map { _ in "\(roll(2) == 0 ? "h" : "w")\(roll(40))" }.joined(separator: " "),
                    earliest: roll(3) == 0 ? roll(200) : 0, underWay: roll(4) == 0)
            }
            let meetings = (0..<roll(4)).map { _ in let from = roll(300) - 20; return range(from, from + 1 + roll(90)) }
            let isBounded = roll(2) == 0
            let latest = isBounded ? 200 * 60 : Int.max
            let plan = P.plan(jobs, lunch: nil, meetings: .init(times: meetings, latestStart: { _ in latest }))
            let underWay = Set(jobs.filter(\.isUnderWay).map(\.id))
            let hands = plan.placed.filter { $0.block.isHandsOn && $0.block.seconds > 0 }.map { $0.start..<$0.end }
            for (index, one) in hands.enumerated() { #expect(!hands.dropFirst(index + 1).contains { $0.overlaps(one) }) }
            for job in jobs {
                let placed = plan.blocks(of: job.id)
                #expect(placed.map(\.block) == job.blocks)
                for (before, after) in zip(placed, placed.dropFirst()) { #expect(after.start == before.end + after.overrun) }
                let clashes = meetings.flatMap { plan.clashes(with: $0, underWay: underWay) }.filter { $0.job == job.id }
                // With all the time in the world, only one already begun can clash.
                if !isBounded, !job.isUnderWay { #expect(clashes.isEmpty) }
                let isHit = placed.indices.contains { index in
                    let isInHand = index == 0 && job.isUnderWay
                    // Its hands-on step ended as the meeting began.
                    let isSet = index > 0 && !placed[index].block.isHandsOn && placed[index - 1].block.isHandsOn
                    return !isInHand && !isSet && meetings.contains { $0.contains(placed[index].start) }
                }
                if isHit { #expect(!clashes.isEmpty) }
            }
        }
    }
}
