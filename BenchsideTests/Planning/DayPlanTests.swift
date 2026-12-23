import Foundation
import Testing

@testable import Benchside

@Suite struct DayPlanTests {
    private typealias F = ProtocolFixtures

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 6) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    // MARK: How long a step takes

    @Test func aMissingTimeNeverHoldsUpTheRest() {
        var plan = DayPlan(startsAt: F.start)
        let steps = [ProtocolStep(name: "Steep", timer: F.minutes(4)), ProtocolStep(name: "Pour"), ProtocolStep(name: "Let it cool")]
        #expect(plan.timing(steps[1]) == .init(seconds: 300, isHandsOn: true, source: .estimate))
        #expect(plan.timing(steps[2]) == .init(seconds: nil, isHandsOn: false, source: .unset))
        let blocks = plan.blocks(steps)
        #expect(blocks.map(\.seconds) == [240, 300, 0])
        #expect(blocks.map(\.isAbout) == [false, true, false] && blocks.map(\.isUnset) == [false, false, true])
        // What the person says wins over both.
        plan.answers[steps[1].id] = .init(step: "Pour", seconds: 60, isHandsOn: true)
        plan.answers[steps[2].id] = .init(step: "Let it cool", seconds: 600, isHandsOn: false)
        #expect(plan.blocks(steps, firstLeft: 30).map(\.seconds) == [30, 60, 600])
        #expect(plan.blocks(steps).allSatisfy { !$0.isAbout && !$0.isUnset })
    }

    @Test func theUsualTimeComesBeforeAnEstimate() {
        var plan = DayPlan(startsAt: F.start)
        let (pour, cool) = (ProtocolStep(name: "Pour"), ProtocolStep(name: "Cool"))
        #expect(plan.timing(pour, usual: 8...11) == .init(seconds: 600, isHandsOn: true, source: .usual))
        #expect(plan.timing(cool, usual: 20...20) == .init(seconds: 1200, isHandsOn: false, source: .usual))
        plan.answers[pour.id] = .init(step: "Pour", seconds: 60, isHandsOn: true)
        #expect(plan.timing(pour, usual: 8...11).source == .said)
        // Said to be a wait, so its length matters.
        plan.answers[pour.id] = .init(step: "Pour", seconds: nil, isHandsOn: false)
        #expect(plan.timing(pour).source == .unset)
    }

    @Test(arguments: ["Incubate", "Centrifuge the tubes", "Grow overnight", "Leave on ice", "Block", "Let it set", "Run the gel"])
    func waitsAreToldByTheirWords(_ name: String) { #expect(ProtocolStep(name: name).isWait) }

    @Test(arguments: ["Label the tubes", "Add 5 mL", "Letter the lids", "Restock", "Pour"])
    func workIsNotAWait(_ name: String) { #expect(!ProtocolStep(name: name).isWait) }

    @Test func anAnswerEndsWhenTheStepIsRewritten() {
        var plan = DayPlan(startsAt: F.start)
        var pour = ProtocolStep(name: "Pour one cup")
        plan.answers[pour.id] = .init(step: pour.name, seconds: 60, isHandsOn: true)
        pour.name = "Pour forty cups"
        #expect(plan.timing(pour).source == .estimate)
    }

    @Test func aWrittenTimeWinsAndCanBeHandsOn() {
        var plan = DayPlan(startsAt: F.start)
        let stir = ProtocolStep(name: "Stir", timer: F.minutes(4))
        plan.answers[stir.id] = .init(step: "Stir", seconds: 60, isHandsOn: true)
        #expect(plan.timing(stir) == .init(seconds: 240, isHandsOn: true, source: .written))
    }

    @Test func aProgramCountsItsCyclesButNotTheLastHold() {
        let part = TimerProgram.Step(duration: TimeSpan(30, .seconds))
        let hold = TimerProgram.Step(duration: nil)
        #expect(TimerProgram(stages: [.init(steps: [part, part], repeats: 3), .init(steps: [hold], repeats: 1)]).wholeSeconds == 180)
        #expect(TimerProgram(stages: [.init(steps: [hold], repeats: 1), .init(steps: [part], repeats: 1)]).wholeSeconds == nil)
        #expect(TimerProgram(stages: [.init(steps: [part, hold], repeats: 2)]).wholeSeconds == nil)
        #expect(TimerProgram(stages: [.init(steps: [hold], repeats: 1)]).wholeSeconds == nil)
    }

    @Test func lunchIsAClockTime() {
        var plan = DayPlan(startsAt: F.start)
        plan.lunch = .init(start: 12 * 60 + 30, minutes: 30)
        #expect(plan.lunch(from: date(10, 9), calendar: calendar) == 12600..<14400)
        #expect(plan.lunch(from: date(10, 12, 45), calendar: calendar) == 0..<900)
        #expect(plan.lunch(from: date(10, 13), calendar: calendar) == nil)
        // The clocks go forward at 2:00 on this night, so noon is an hour sooner.
        plan.lunch = .init(start: 12 * 60, minutes: 30)
        #expect(plan.lunch(from: date(8, 1, month: 3), calendar: calendar)?.lowerBound == 10 * 3600)
        plan.lunch = nil
        #expect(plan.lunch(from: date(10, 9), calendar: calendar) == nil)
    }

    // MARK: From one day to the next

    @Test func whatWasNotDoneIsStillThereTheNextDay() {
        var plan = DayPlan(startsAt: date(10, 9))
        let (left, begun) = (UUID(), UUID())
        plan.items = [.init(protocolID: left, notBefore: date(10, 14)), .init(protocolID: begun, run: UUID())]
        plan.tasks = [
            .init(id: UUID(), words: "Email", notBefore: date(10, 15)), .init(id: UUID(), words: "Done", doneAt: date(10, 11)),
        ]
        plan.order = [left]
        let sameDay = plan
        plan.roll(to: date(10, 18), calendar: calendar)
        #expect(plan == sameDay)
        plan.roll(to: date(11, 8), calendar: calendar)
        #expect(plan.startsAt == date(11, 8) && plan.order == nil)
        #expect(plan.items == [.init(protocolID: left)])
        #expect(plan.tasks?.map(\.words) == ["Email"] && plan.tasks?.first?.notBefore == nil)
    }

    @Test func whatWasPutOffComesBackOnItsDay() {
        var plan = DayPlan(startsAt: date(10, 9))
        let id = UUID()
        plan.items = [.init(protocolID: id, notBefore: date(12, 14), day: date(12, 0))]
        plan.tasks = [.init(id: UUID(), words: "Email", day: date(11, 0))]
        plan.roll(to: date(11, 8), calendar: calendar)
        #expect(plan.items.first?.day == date(12, 0) && plan.tasks?.first?.day == nil)
        plan.roll(to: date(12, 8), calendar: calendar)
        #expect(plan.items == [.init(protocolID: id, notBefore: date(12, 14))])
        #expect(plan.tasks?.count == 1)
    }

    /// The first versions planned tomorrow by moving the start of the whole plan.
    @Test func anOldPlanForTomorrowKeepsItsDay() {
        var plan = DayPlan(startsAt: date(12, 9))
        plan.items = [.init(protocolID: UUID())]
        plan.roll(to: date(11, 20), calendar: calendar)
        #expect(plan.startsAt == date(11, 20) && plan.items[0].day == date(12, 0))
    }

    @Test func picking() {
        var plan = DayPlan(startsAt: F.start)
        let (one, two) = (UUID(), UUID())
        plan.toggle(one)
        plan.toggle(two)
        #expect(plan.items.map(\.id) == [one, two])
        plan.toggle(one)
        #expect(plan.items.map(\.id) == [two])
    }

    @Test func aPlanReadsBack() throws {
        var plan = DayPlan(startsAt: F.start)
        plan.items = [.init(protocolID: UUID(), notBefore: F.at(60))]
        plan.answers[UUID()] = .init(step: "Pour", seconds: 60, isHandsOn: true)
        plan.tasks = [.init(id: UUID(), words: "Email", minutes: 20, after: UUID(), day: F.start)]
        (plan.order, plan.expected) = ([UUID()], [UUID(): F.start])
        #expect(try JSONDecoder().decode(DayPlan.self, from: JSONEncoder().encode(plan)) == plan)
    }

    @Test func theDayEndsWhenTheyLeaveOrAtMidnight() {
        var plan = DayPlan(startsAt: date(10, 9))
        #expect(plan.hours(from: date(10, 9), calendar: calendar) == .init(end: 15 * 3600, dawn: 21 * 3600))
        plan.leave = 17 * 60 + 30
        #expect(plan.hours(from: date(10, 9), calendar: calendar).end == 8 * 3600 + 1800)
        #expect(plan.leaving(on: date(10, 9), calendar: calendar) == date(10, 17, 30))
        // Still there after it: the rest of the evening counts.
        #expect(plan.leaving(on: date(10, 18), calendar: calendar) == nil)
        #expect(plan.hours(from: date(10, 18), calendar: calendar).end == 6 * 3600)
    }

    // MARK: Running late

    @Test func lateCountsFromWhenThingsWereToBegin() {
        var plan = DayPlan(startsAt: F.start)
        let (one, two) = (UUID(), UUID())
        plan.items = [.init(protocolID: one), .init(protocolID: two, notBefore: F.at(3600))]
        plan.expect([one: F.at(0), two: F.at(3600)], hasBegun: false)
        // Nothing has begun, so a later start is no delay. A time they set themselves is.
        plan.expect([one: F.at(1200), two: F.at(3600)], hasBegun: false)
        #expect(plan.late([one: F.at(1200), two: F.at(3600)]) == nil)
        #expect(plan.late([one: F.at(1200), two: F.at(4800)]) == 1200)
        plan.expect([one: F.at(2400), two: F.at(4800)], hasBegun: true)
        #expect(plan.late([one: F.at(2400), two: F.at(3600)]) == 1200)
        #expect(plan.late([one: F.at(1300)]) == nil, "A few minutes are not worth a word.")
        plan.expect([two: F.at(4800)], hasBegun: true)
        #expect(plan.expected?.keys.contains(one) == false)
    }

    /// The JSON of the first version, which knew nothing of leaving or getting ready.
    @Test func aPlanSavedEarlierStillReads() throws {
        let saved = #"{"startsAt":800000000,"items":[],"answers":[]}"#
        let plan = try JSONDecoder().decode(DayPlan.self, from: Data(saved.utf8))
        #expect(plan.leave == nil && plan.prep == nil && plan.startsAt == F.start)
        let id = UUID()
        let item = #"{"startsAt":800000000,"items":[{"protocolID":"\#(id.uuidString)","notBefore":800003600}],"answers":[],"leave":1050}"#
        let old = try JSONDecoder().decode(DayPlan.self, from: Data(item.utf8))
        #expect(old.items == [.init(protocolID: id, notBefore: F.at(3600))] && old.tasks == nil)
    }
}
