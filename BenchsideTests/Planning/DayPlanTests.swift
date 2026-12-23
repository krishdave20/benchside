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

    @Test func aStepWithoutATimeIsAskedAbout() {
        var plan = DayPlan(startsAt: F.start)
        let (steep, pour) = (ProtocolStep(name: "Steep", timer: F.minutes(4)), ProtocolStep(name: "Pour"))
        #expect(plan.missing([steep, pour]) == [pour])
        #expect(plan.blocks([steep, pour]) == nil)
        plan.answers[pour.id] = .init(step: "Pour", seconds: 60, isHandsOn: true)
        #expect(plan.blocks([steep, pour])?.map(\.seconds) == [240, 60])
        #expect(plan.blocks([steep, pour])?.map(\.isHandsOn) == [false, true])
        #expect(plan.blocks([steep, pour], firstLeft: 30)?.map(\.seconds) == [30, 60])
    }

    @Test func anAnswerEndsWhenTheStepIsRewritten() {
        var plan = DayPlan(startsAt: F.start)
        var pour = ProtocolStep(name: "Pour one cup")
        plan.answers[pour.id] = .init(step: pour.name, seconds: 60, isHandsOn: true)
        pour.name = "Pour forty cups"
        #expect(plan.missing([pour]) == [pour])
    }

    @Test func aWrittenTimeWinsAndCanBeHandsOn() {
        var plan = DayPlan(startsAt: F.start)
        let stir = ProtocolStep(name: "Stir", timer: F.minutes(4))
        plan.answers[stir.id] = .init(step: "Stir", seconds: 60, isHandsOn: true)
        #expect(plan.timing(stir) == .init(seconds: 240, isHandsOn: true, isWritten: true))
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

    @Test func yesterdaysPlanBecomesTodays() {
        var plan = DayPlan(startsAt: date(10, 9))
        plan.items = [.init(protocolID: UUID(), notBefore: date(10, 14), run: UUID())]
        let sameDay = plan
        plan.roll(to: date(10, 18), calendar: calendar)
        #expect(plan == sameDay)
        plan.roll(to: date(11, 8), calendar: calendar)
        #expect(plan.startsAt == date(11, 8))
        #expect(plan.items == [.init(protocolID: sameDay.items[0].id)])
        // One made the evening before is left alone.
        plan.startsAt = date(12, 9)
        plan.roll(to: date(11, 20), calendar: calendar)
        #expect(plan.startsAt == date(12, 9))
    }

    @Test func pickingAndOrdering() {
        var plan = DayPlan(startsAt: F.start)
        let (one, two) = (UUID(), UUID())
        plan.toggle(one)
        plan.toggle(two)
        plan.shift(two, by: -1)
        plan.shift(two, by: -1)
        #expect(plan.items.map(\.id) == [two, one])
        plan.toggle(two)
        #expect(plan.items.map(\.id) == [one])
    }

    @Test func aPlanReadsBack() throws {
        var plan = DayPlan(startsAt: F.start)
        plan.items = [.init(protocolID: UUID(), notBefore: F.at(60))]
        plan.answers[UUID()] = .init(step: "Pour", seconds: 60, isHandsOn: true)
        #expect(try JSONDecoder().decode(DayPlan.self, from: JSONEncoder().encode(plan)) == plan)
    }

    @Test func aPlanRunningPastTheTimeToLeaveSaysByHowMuch() {
        var plan = DayPlan(startsAt: date(10, 9))
        #expect(plan.pastLeaving(from: date(10, 9), to: date(10, 23), calendar: calendar) == nil)
        plan.leave = 17 * 60 + 30
        #expect(plan.pastLeaving(from: date(10, 9), to: date(10, 17, 30), calendar: calendar) == nil)
        #expect(plan.pastLeaving(from: date(10, 9), to: date(10, 18), calendar: calendar) == 1800)
        // Already past it: only what is left to do counts.
        #expect(plan.pastLeaving(from: date(10, 18), to: date(10, 19), calendar: calendar) == 3600)
        #expect(plan.pastLeaving(from: date(10, 9), to: date(10, 9), calendar: calendar) == nil)
    }

    /// The JSON of the first version, which knew nothing of leaving or getting ready.
    @Test func aPlanSavedEarlierStillReads() throws {
        let saved = #"{"startsAt":800000000,"items":[],"answers":[]}"#
        let plan = try JSONDecoder().decode(DayPlan.self, from: Data(saved.utf8))
        #expect(plan.leave == nil && plan.prep == nil && plan.startsAt == F.start)
    }
}
