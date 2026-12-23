import Foundation
import Testing

@testable import Benchside

@Suite struct DayLinesTests {
    private typealias P = DayPlanner

    /// "h5 w30" is 5 minutes of work and then a 30 minute wait. "u" is a wait without a time.
    private func job(_ text: String, earliest: Int = 0, underWay: Bool = false, after: UUID? = nil) -> P.Job {
        let blocks = text.split(separator: " ").map { part in
            P.Block(
                step: UUID(), name: String(part), seconds: (Int(part.dropFirst()) ?? 0) * 60, isHandsOn: part.first == "h",
                isUnset: part.first == "u")
        }
        return P.Job(id: UUID(), blocks: blocks, earliest: earliest * 60, isUnderWay: underWay, after: after)
    }

    private func start(_ plan: P.Plan, _ job: P.Job) -> Int? { plan.blocks(of: job.id).first.map { $0.start / 60 } }
    private func hours(_ minutes: Int) -> P.Hours { .init(end: minutes * 60, dawn: 1000 * 60) }

    // MARK: What fits

    @Test func smallThingsGoIntoAWait() {
        let (long, email, order) = (job("h10 w60 h10"), job("h20"), job("h15"))
        let plan = P.plan([long, email, order], lunch: nil, hours: hours(80))
        #expect(plan.left.isEmpty)
        #expect(start(plan, email) == 10 && start(plan, order) == 30 && plan.end == 80 * 60)
    }

    @Test func whatDoesNotFitIsNamedAndMakesRoom() {
        let (one, big, small) = (job("h30"), job("h60"), job("h15"))
        let plan = P.plan([one, big, small], lunch: nil, hours: hours(60))
        #expect(plan.left == [big.id])
        #expect(start(plan, small) == 30)
    }

    @Test func nothingFitsWithTenMinutesLeft() {
        let jobs = [job("h30"), job("h20 w10"), job("w30 h5")]
        let plan = P.plan(jobs, lunch: nil, hours: hours(10))
        #expect(plan.placed.isEmpty && plan.left == jobs.map(\.id))
    }

    /// Nobody can leave it, so it is shown however long it runs.
    @Test func oneUnderWayIsNeverLeftOut() {
        let run = job("h30 w60 h10", underWay: true)
        #expect(P.plan([run], lunch: nil, hours: hours(20)).left.isEmpty)
    }

    @Test func anOvernightWaitCanBeStartedBeforeLeaving() {
        let hours = P.Hours(end: 60 * 60, dawn: 700 * 60)
        #expect(P.plan([job("h30 w900 h20")], lunch: nil, hours: hours).left.isEmpty)
        #expect(P.plan([job("h30 w900")], lunch: nil, hours: hours).left.isEmpty)
        #expect(P.plan([job("h30 w200 h20")], lunch: nil, hours: hours).left.count == 1, "It would end in the night.")
    }

    @Test func aMeetingInTheMiddleIsKeptFree() {
        let (one, two) = (job("h20 w60 h10"), job("h30"))
        let plan = P.plan([one, two], lunch: nil, meetings: .init(times: [(30 * 60)..<(60 * 60)]), hours: hours(200))
        #expect(start(plan, one) == 0 && start(plan, two) == 90)
        #expect(plan.clashes(with: (30 * 60)..<(60 * 60)).isEmpty)
    }

    // MARK: One after another

    @Test func afterWaitsForTheEnd() {
        let pcr = job("h10 w60")
        let gel = job("h15", after: pcr.id)
        let plan = P.plan([gel, pcr], lunch: nil)
        #expect(start(plan, pcr) == 0 && start(plan, gel) == 70)
    }

    @Test func whatComesAfterSomethingLeftOutIsLeftOutToo() {
        let pcr = job("h100")
        let gel = job("h5", after: pcr.id)
        #expect(P.plan([gel, pcr], lunch: nil, hours: hours(60)).left == [pcr.id, gel.id])
    }

    @Test func twoThatWaitForEachOtherStillBegin() {
        let (one, two) = (UUID(), UUID())
        let block = P.Block(step: UUID(), name: "a", seconds: 60, isHandsOn: true)
        let plan = P.plan([.init(id: one, blocks: [block], after: two), .init(id: two, blocks: [block], after: one)], lunch: nil)
        #expect(plan.placed.map(\.job) == [one, two])
        #expect(P.plan([.init(id: one, blocks: [block], after: UUID())], lunch: nil).placed.count == 1)
    }

    // MARK: The list

    @Test func everythingIsInOneListInOrder() throws {
        let (pcr, email) = (job("h10 w60 h10"), job("h20"))
        let plan = P.plan([pcr, email], lunch: 7200..<9000)
        let bell = DayLine.Moment(id: UUID(), at: 300)
        let lines = DayLines(
            plan: plan, tasks: [email.id], meetings: [("m", 9000..<9600)], thaws: [.init(id: pcr.id, at: 0)], reminders: [bell],
            timers: [.init(id: UUID(), at: 5000)], leave: 20000
        ).all
        let kinds = lines.map { line in
            switch line.kind {
            case .work: "work"; case .wait: "wait"; case .task: "task"; case .meeting: "meeting"; case .lunch: "lunch"; case .prep: "prep"
            case .thaw: "thaw"; case .reminder: "reminder"; case .timer: "timer"; case .leave: "leave"
            }
        }
        #expect(kinds == ["thaw", "work", "reminder", "wait", "task", "work", "timer", "lunch", "meeting", "leave"])
        #expect(lines[4].during == pcr.blocks[1].step)
        #expect(lines.filter { $0.during != nil }.count == 1)
        #expect(Set(lines.map(\.id)).count == lines.count)
    }

    @Test func shortWaitsStayInTheWork() {
        let one = job("h5 w2 h5 w2 h5 w30 h5")
        let lines = DayLines(plan: P.plan([one], lunch: nil)).all
        #expect(lines.map { ($0.end - $0.start) / 60 } == [19, 30, 5])
        // The one in hand is on its own, for its timer.
        let run = job("w2 h5", underWay: true)
        #expect(DayLines(plan: P.plan([run], lunch: nil), underWay: [run.id]).all.count == 2)
    }

    @Test func aWaitWithoutATimeIsMarkedAndTheRestStillPlaced() throws {
        let one = job("h5 u h10")
        let lines = DayLines(plan: P.plan([one], lunch: nil)).all
        try #require(lines.count == 3)
        #expect(lines.map(\.isUnset) == [false, true, false] && lines.map(\.isOpen) == [false, false, true])
        #expect(lines[2].start == 300)
    }

    @Test func whatComesAfterMidnightIsAnotherDays() {
        let run = job("h10 w900 h10", underWay: true)
        let lines = DayLines(plan: P.plan([run], lunch: nil), end: 200 * 60).all
        #expect(lines.count == 2 && lines.last?.end == 910 * 60)
    }

    @Test func anEmptyDayHasNoLines() { #expect(DayLines(plan: P.plan([], lunch: nil)).all.isEmpty) }
}

@Suite struct LikelyTodayTests {
    /// A Thursday at noon, UTC.
    private let now = Date(timeIntervalSince1970: 1_798_113_600 + 86400 + 43200)
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    private func find(_ runs: [(UUID, Double)], _ kept: [UUID] = [], out: Set<UUID> = []) -> [UUID] {
        LikelyToday.find(
            runs: runs.map { .init(protocolID: $0.0, startedAt: now.addingTimeInterval(-$0.1 * 86400)) }, keptAtHand: kept,
            leavingOut: out, now: now, calendar: calendar)
    }

    @Test func thisWeekdayComesFirstThenTheLatestThenPins() {
        let (a, b, c, d) = (UUID(), UUID(), UUID(), UUID())
        #expect(find([(a, 1), (b, 7), (c, 14)], [d]) == [b, a, c])
        #expect(find([(a, 1)], [a, d]) == [a, d])
        #expect(find([(a, 1), (b, 7)], [d], out: [b]) == [a, d])
        #expect(find([(a, 0), (b, 90)]).isEmpty, "Today's are in the day already, and old ones say little.")
        #expect(find([]).isEmpty)
    }
}
