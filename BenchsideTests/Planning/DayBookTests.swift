import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct DayBookTests {
    private typealias F = ProtocolFixtures

    private final class Clock { var now = ProtocolFixtures.start }
    private final class FakeTimers: TimerStarting, TimerLooking {
        var runs: [TimerRun.ID: TimerRun] = [:]
        let clock: Clock
        init(_ clock: Clock) { self.clock = clock }

        func start(name: String?, program: TimerProgram) throws -> TimerRun.ID {
            let run = try TimerRun(name: name, program: program, start: clock.now)
            runs[run.id] = run
            return run.id
        }
        func timer(_ id: TimerRun.ID) -> TimerRun? { runs[id] }
    }

    private let clock: Clock
    private let timers: FakeTimers
    private let library = ItemKeeper<SavedProtocol>(store: FakeItemStore<SavedProtocol>())
    private let desk: ProtocolDesk
    private let defaults: UserDefaults
    private let tea: UUID
    private let toast: UUID

    init() throws {
        let clock = Clock()
        let timers = FakeTimers(clock)
        self.clock = clock
        self.timers = timers
        let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { clock.now })
        desk = ProtocolDesk(
            runs: FakeItemStore<FollowedRun>(), library: library, timers: timers, log: log, now: { clock.now })
        defaults = try #require(UserDefaults(suiteName: "DayBookTests.\(UUID())"))
        tea = try library.add(ProtocolContent(name: "Tea", steps: [
            ProtocolStep(name: "Steep", timer: F.minutes(10)), ProtocolStep(name: "Pour"),
        ]))
        toast = try library.add(ProtocolContent(name: "Toast", steps: [ProtocolStep(name: "Wait", timer: F.minutes(5))]))
    }

    private func book() -> DayBook {
        let clock = clock
        let book = DayBook(library: library, desk: desk, board: timers, defaults: defaults, now: { clock.now })
        book.change { $0.lunch = nil }
        return book
    }

    private func answerPour(_ book: DayBook) throws {
        let pour = try #require(library[tea]?.content.steps[1])
        book.change { $0.answers[pour.id] = .init(step: "Pour", seconds: 120, isHandsOn: true) }
    }

    private func look(at book: DayBook) -> DayBook.Look { book.look(at: clock.now, leads: ReadyLeads()) }

    private func row(_ book: DayBook, _ id: UUID) throws -> DayBook.Row {
        try #require(book.day(at: clock.now).rows.first { $0.id == id })
    }

    /// Steep has a time, and Pour gets an estimate. A wait without one is named, and the rest still placed.
    @Test func aMissingTimeNeverHidesTheDay() throws {
        let cake = try library.add(ProtocolContent(name: "Cake", steps: [
            ProtocolStep(name: "Mix"), ProtocolStep(name: "Let it cool"), ProtocolStep(name: "Slice"),
        ]))
        let book = book()
        book.change { $0.toggle(tea); $0.toggle(cake) }
        #expect(try row(book, tea).placed.map(\.block.seconds) == [600, 300])
        #expect(try row(book, cake).unset.map(\.name) == ["Let it cool"])
        #expect(try row(book, cake).placed.count == 3)
        #expect(look(at: book).lines.contains { $0.isUnset })
        try answerPour(book)
        #expect(try row(book, tea).placed.map(\.block.seconds) == [600, 120])
    }

    @Test func aLateStartMovesTheRest() throws {
        let book = book()
        book.change { $0.toggle(toast) }
        clock.now = F.at(1800)
        let day = book.day(at: clock.now)
        #expect(day.date(try #require(day.rows[0].placed.first).start) >= F.at(1740))
        #expect(day.start <= clock.now)
    }

    @Test func startingOpensOneRunAndCountsItsTimer() throws {
        let book = book()
        try answerPour(book)
        book.change { $0.toggle(tea) }
        let run = try #require(try book.start(tea))
        #expect(try book.start(tea) == run)
        #expect(try row(book, tea).state == .underWay(run))
        try desk.startTimer(run)
        clock.now = F.at(240)
        #expect(try row(book, tea).placed.map(\.block.seconds) == [360, 120])
        try desk.next(run)
        #expect(try row(book, tea).placed.map(\.block.name) == ["Pour"])
        try desk.finish(run)
        #expect(try row(book, tea).state == .done)
        #expect(try row(book, tea).placed.isEmpty)
    }

    @Test func oneStartedElsewhereCounts() throws {
        let book = book()
        book.change { $0.toggle(toast) }
        let run = try desk.start(try #require(library[toast]))
        #expect(try row(book, toast).state == .underWay(run))
    }

    @Test func aDeletedProtocolLeavesThePlan() throws {
        let book = book()
        book.change { $0.toggle(toast) }
        library.remove(toast)
        #expect(book.day(at: clock.now).rows.isEmpty)
        #expect(try book.start(toast) == nil)
    }

    @Test func thePlanIsKeptWhenTheAppCloses() throws {
        let first = book()
        try answerPour(first)
        first.change { $0.toggle(tea) }
        #expect(book().plan == first.plan)
    }

    @Test func thePlanGoesAroundTheCalendar() throws {
        let book = book()
        book.change { $0.toggle(toast) }
        let start = book.day(at: clock.now).start
        var meeting = PlanMeeting(id: "a", title: "Seminar", start: start, end: start.addingTimeInterval(1800))
        book.sources.meetings = { [meeting] in [meeting] }
        #expect(try row(book, toast).placed.map(\.start) == [1800])
        #expect(book.day(at: clock.now).shownMeetings == [meeting])
        meeting.isLeftOut = true
        book.sources.meetings = { [meeting] in [meeting] }
        #expect(try row(book, toast).placed.map(\.start) == [0])
        #expect(book.day(at: clock.now).shownMeetings == [meeting], "It stays in the list, to put it back.")
    }

    /// Put on the calendar from the plan, a protocol comes back as an event with its own name.
    @Test func aProtocolDoesNotBlockItself() throws {
        let book = book()
        book.change { $0.toggle(toast) }
        let start = book.day(at: clock.now).start
        book.sources.meetings = { [PlanMeeting(id: "a", title: "Toast", start: start, end: start.addingTimeInterval(300))] }
        #expect(try row(book, toast).placed.map(\.start) == [0])
        #expect(book.day(at: clock.now).meetings.isEmpty)
    }

    // MARK: Leaving the bench

    private func look(_ book: DayBook) -> BenchBreak {
        book.benchBreak(TimerSet(runs: Array(timers.runs.values)), at: clock.now)
    }

    @Test func aBreakLastsUntilTheStepAfterTheWait() throws {
        let book = book()
        book.change { $0.toggle(tea) }
        // Not begun, so nothing needs anybody.
        #expect(look(book).isEmpty)
        let run = try #require(try book.start(tea))
        // The wait has no timer yet, so nobody can say how long it is.
        #expect(look(book).uncounted == [.step("Steep", of: "Tea")])
        #expect(look(book).next == nil)
        try desk.startTimer(run)
        clock.now = F.at(240)
        // "Pour" has no time of its own, and that does not matter here.
        #expect(look(book).next == .init(reason: .step("Pour", of: "Tea"), date: F.at(600), isEstimate: false))
        #expect(look(book).coming.count == 1)
        clock.now = F.at(700)
        #expect(look(book).now == [.step("Pour", of: "Tea")])
        try desk.next(run)
        #expect(look(book).now.contains(.step("Pour", of: "Tea")))
    }

    @Test func aProtocolPlannedForLaterCounts() {
        let book = book()
        book.change { $0.toggle(toast); $0.items[0].notBefore = F.at(3600) }
        let next = look(book).next
        #expect(next?.reason == .planned("Toast"))
        #expect(next?.isEstimate == true)
        #expect(abs((next?.date ?? .distantPast).timeIntervalSince(F.at(3600))) <= 60)
    }

    // MARK: Getting ready

    @MainActor private final class Meetings { var all: [PlanMeeting] = [] }

    private let ten = ReadyLeads()

    private func bake(_ steps: [ProtocolStep]) throws -> UUID { try library.add(ProtocolContent(name: "Bread", steps: steps)) }

    private func oven(_ name: String = "Bake") -> ProtocolStep {
        ProtocolStep(name: name, timer: F.minutes(30), ready: [Preparation(kind: .heat, thing: "oven")])
    }

    private func prep(_ book: DayBook) -> PrepPlanner.Plan { book.prep(book.day(at: clock.now), at: clock.now, leads: ten) }

    @Test func prepMovesWithALateStart() throws {
        let bread = try bake([ProtocolStep(name: "Rise", timer: F.minutes(60)), oven()])
        let book = book()
        book.change { $0.toggle(bread) }
        let early = try #require(prep(book).groups.first?.first)
        #expect(early.at == 3000 && early.need.number == 2)
        clock.now = F.at(1800)
        let day = book.day(at: clock.now)
        #expect(day.date(try #require(prep(book).groups.first?.first).at) >= F.at(1800 + 3000 - 60))
    }

    @Test func prepStaysOutOfAMeeting() throws {
        let bread = try bake([ProtocolStep(name: "Rise", timer: F.minutes(60)), oven()])
        let book = book()
        book.change { $0.toggle(bread) }
        var meeting = PlanMeeting(id: "m", title: "Tasting", start: F.at(2700), end: F.at(3300))
        let calendar = Meetings()
        calendar.all = [meeting]
        book.sources.meetings = { calendar.all }
        // It would be due at 3000, in the middle.
        #expect(prep(book).groups.first?.first?.at == 2700)
        meeting.isLeftOut = true
        calendar.all = [meeting]
        #expect(prep(book).groups.first?.first?.at == 3000)
    }

    @Test func aStepWithoutATimeIsNamedInsteadOfGuessed() throws {
        let bread = try bake([ProtocolStep(name: "Let it rise"), oven()])
        let book = book()
        book.change { $0.toggle(bread) }
        #expect(prep(book).groups.isEmpty)
        #expect(prep(book).untimed.first?.after == .init(name: "Let it rise", isInHand: false))
        #expect(!look(at: book).lines.contains { if case .prep = $0.kind { true } else { false } })
        _ = try book.start(bread)
        #expect(prep(book).untimed.first?.after == .init(name: "Let it rise", isInHand: true))
        #expect(look(at: book).lines.contains { if case .prep = $0.kind { true } else { false } })
    }

    @Test func aRunUnderWayKeepsItsTimesIfALaterStepHasNone() throws {
        let bread = try bake([ProtocolStep(name: "Rise", timer: F.minutes(60)), oven(), ProtocolStep(name: "Slice")])
        let book = book()
        book.change { $0.toggle(bread) }
        let run = try #require(try book.start(bread))
        try desk.startTimer(run)
        clock.now = F.at(1200)
        #expect(prep(book).groups.first?.first?.at == 1800)
    }

    @Test func whatIsReadyLeavesTheListAndComesBackWithUndo() throws {
        let bread = try bake([ProtocolStep(name: "Rise", timer: F.minutes(60)), oven()])
        let book = book()
        book.change { $0.toggle(bread) }
        let need = try #require(prep(book).groups.first?.first?.need)
        let undo = book.settle(need)
        #expect(prep(book).isEmpty)
        undo()
        #expect(prep(book).groups.first?.first?.need == need)
        // Under way, the page that follows the run hears of it as well.
        let run = try #require(try book.start(bread))
        let again = book.settle(need)
        #expect(desk[run]?.isReady(need.ahead.id) == true)
        #expect(prep(book).isEmpty)
        again()
        #expect(!prep(book).isEmpty)
    }

    @Test func aTimeTheyPickIsKeptUntilTheyLetGo() throws {
        let bread = try bake([ProtocolStep(name: "Rise", timer: F.minutes(60)), oven()])
        let book = book()
        book.change { $0.toggle(bread) }
        let id = try #require(prep(book).groups.first?.first?.id)
        book.move(prep: id, to: F.at(600))
        #expect(abs((prep(book).groups.first?.first?.at ?? 0) - 600) <= 60)
        book.move(prep: id, to: nil)
        #expect(prep(book).groups.first?.first?.at == 3000)
    }

    // MARK: Things to say

    private func cues(_ book: DayBook, session: Session? = nil, last: Session? = nil, list: LeavingList = .init()) -> [DayCue] {
        book.cues(
            session: session, last: last, timers: TimerSet(runs: Array(timers.runs.values)), leaving: list, leads: ten, at: clock.now)
    }

    @Test func comingInSaysWhatIsOnAndWhatIsOpen() throws {
        let book = book()
        #expect(cues(book, session: Session(startedAt: F.start)).isEmpty)
        book.change { $0.toggle(tea); $0.toggle(toast) }
        _ = try book.start(toast)
        let session = Session(startedAt: F.at(60))
        clock.now = F.at(120)
        let cue = try #require(cues(book, session: session).first)
        #expect(cue.kind == .wayIn(planned: ["Tea"], open: ["Toast"]))
        #expect(cue.due == F.at(60) && cue.expires == F.at(660))
        clock.now = F.at(180)
        #expect(cues(book, session: session).first?.id == cue.id)
        // Planned for another day.
        _ = book.putOff(tea)
        #expect(cues(book, session: session).first?.kind == .wayIn(planned: [], open: ["Toast"]))
    }

    @Test func leavingSaysWhatIsGoingAndThenTheList() throws {
        let book = book()
        var session = Session(startedAt: F.start)
        try session.end(at: F.at(600))
        clock.now = F.at(610)
        #expect(cues(book, last: session).isEmpty)
        var list = LeavingList()
        list.add("Kettle off")
        #expect(cues(book, last: session, list: list).map(\.kind) == [.headingOut([], list: ["Kettle off"])])
        _ = try timers.start(name: "Oven", program: F.minutes(5))
        guard case .headingOut(let ends, _)? = cues(book, last: session, list: list).first?.kind else { Issue.record(); return }
        #expect(ends.count == 1)
        // Someone back at the bench is not on the way out.
        #expect(cues(book, session: Session(startedAt: F.at(605)), last: session, list: list).isEmpty)
    }

    @Test func onlyATimeOfItsOwnIsAnnounced() throws {
        let bread = try bake([oven()])
        let book = book()
        book.change { $0.toggle(bread) }
        // It could begin at any moment, so there is no moment to announce.
        #expect(cues(book).isEmpty)
        book.change { $0.items[0].notBefore = F.at(3600) }
        let all = cues(book)
        #expect(all.count == 2)
        let ids = Set(all.map(\.id))
        let ready = try #require(all.first { if case .ready = $0.kind { true } else { false } })
        #expect(abs(ready.due.timeIntervalSince(F.at(3000))) <= 60)
        clock.now = F.at(1500)
        #expect(Set(cues(book).map(\.id)) == ids)
        // Moving it makes it news again.
        book.change { $0.items[0].notBefore = F.at(7200) }
        #expect(Set(cues(book).map(\.id)).isDisjoint(with: ids))
    }

    @Test func aRunUnderWaySpeaksForItself() throws {
        let bread = try bake([ProtocolStep(name: "Rise", timer: F.minutes(60)), oven()])
        let book = book()
        book.change { $0.toggle(bread) }
        let run = try #require(try book.start(bread))
        try desk.startTimer(run)
        #expect(cues(book).isEmpty)
    }
}
