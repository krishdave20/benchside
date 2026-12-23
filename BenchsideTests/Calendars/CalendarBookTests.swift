import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct CalendarBookTests {
    private final class Clock { var now = Date.distantPast }
    private let clock = Clock()
    private let defaults: UserDefaults
    private let meetings = FakeItemStore<LabMeeting>()
    private let week: MyWeek
    /// Nine in the morning, on the phone's own clock.
    private let morning: Date

    init() throws {
        morning = try WeekFixtures.day(2026, 1, 12).date().addingTimeInterval(-3 * 3600)
        let clock = clock
        clock.now = morning
        defaults = try #require(UserDefaults(suiteName: "calendars.\(UUID())"))
        week = MyWeek(
            log: SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { clock.now }),
            marks: FakeItemStore<NoteMark>(), meetings: meetings, drafts: FakeItemStore<MethodsDraft>(), defaults: defaults,
            now: { clock.now })
    }

    private func at(_ hours: Double, day: Int = 0) -> Date { morning.addingTimeInterval((hours - 9) * 3600 + Double(day) * 86400) }

    private static let calendars = [
        CalendarInfo(id: "work", name: "Work", account: "Exchange", accountID: "x"),
        CalendarInfo(id: "home", name: "Home", account: "iCloud", accountID: "i"),
    ]

    private func fake(_ access: CalendarAccess = .notAsked, answer: CalendarAccess = .full, events: [CalendarEvent] = []) -> FakeCalendars {
        FakeCalendars(access, answer: answer, calendars: Self.calendars, events: events)
    }

    private func book(_ reader: FakeCalendars) -> CalendarBook {
        let clock = clock
        return CalendarBook(reader: reader, week: week, defaults: defaults, now: { clock.now })
    }

    /// On, allowed, and with Work ticked.
    private func ready(_ events: [CalendarEvent]) async -> (CalendarBook, FakeCalendars) {
        let reader = fake(events: events)
        let book = book(reader)
        await book.turnOn()
        await book.toggle("work")
        return (book, reader)
    }

    private func link(_ event: CalendarEvent) -> LabMeeting {
        var meeting = LabMeeting(kind: .oneToOne, day: CalendarDay(event.start))
        meeting.add(.init(.need, "which ladder?"))
        meeting.take(event)
        week.put(meeting)
        return meeting
    }

    // MARK: Permission

    @Test func nothingIsAskedOrReadUntilItIsTurnedOn() async {
        let reader = fake(.full, events: [.example(start: at(10))])
        let book = book(reader)
        await book.refresh()
        #expect(!book.isOn && !book.isBlocked && book.accounts.isEmpty && book.events.isEmpty)
        #expect(await reader.timesAsked == 0)
        #expect(await reader.timesRead == 0)
    }

    @Test func turningItOnTicksNothing() async {
        let reader = fake(events: [.example(start: at(10))])
        let book = book(reader)
        await book.turnOn()
        #expect(await reader.timesAsked == 1)
        #expect(book.accounts.map(\.name) == ["Exchange", "iCloud"])
        #expect(book.ticked.isEmpty && book.events.isEmpty)
        #expect(await reader.readFrom.isEmpty, "Without a tick, not even an empty question goes out.")
    }

    @Test func onlyTickedCalendarsAreRead() async {
        let (book, reader) = await ready([.example("a", start: at(10)), .example("b", calendar: "home", start: at(11))])
        #expect(book.events.map(\.series) == ["a"])
        #expect(await reader.readFrom.allSatisfy { $0 == ["work"] })
        await book.toggle("work")
        #expect(book.events.isEmpty && book.ticked.isEmpty)
    }

    @Test(arguments: [CalendarAccess.denied, .restricted, .addOnly]) func aNoIsShownAndNothingIsRead(answer: CalendarAccess) async {
        let reader = fake(answer: answer, events: [.example(start: at(10))])
        let book = book(reader)
        await book.turnOn()
        #expect(book.isBlocked && book.access == answer && book.accounts.isEmpty)
        #expect(await reader.timesRead == 0)
        // Allowed later, in the iPhone's Settings.
        await reader.set(.full)
        await book.refresh()
        #expect(!book.isBlocked && book.accounts.count == 2)
    }

    @Test func accessTakenAwayLaterClearsTheScreenAndKeepsTheTicks() async {
        let event = CalendarEvent.example(start: at(10))
        let (book, reader) = await ready([event])
        let meeting = link(event)
        #expect(book.standing(of: meeting) == .same)
        await reader.set(.denied)
        await book.refresh()
        #expect(book.isBlocked && book.events.isEmpty && book.planMeetings.isEmpty && book.spokenUpdates.isEmpty)
        #expect(book.ticked == ["work"])
        #expect(book.standing(of: meeting) == nil, "Not being able to look is not the same as gone.")
        await reader.set(.full)
        await book.refresh()
        #expect(book.events == [event])
    }

    @Test func theTicksAreKeptWhenTheAppCloses() async {
        let (first, reader) = await ready([.example(start: at(10))])
        first.setLeftOut(first.planMeetings[0], true)
        let second = book(reader)
        #expect(second.isOn && second.ticked == ["work"] && second.events.isEmpty)
        await second.refresh()
        #expect(second.planMeetings.map(\.isLeftOut) == [true])
        clock.now = at(9, day: 2)
        await second.refresh()
        #expect(second.leftOut.isEmpty, "An event that is over is forgotten.")
    }

    // MARK: Lab meetings

    @Test func aMovedEventIsOfferedAndTheMeetingWaits() async throws {
        let (book, reader) = await ready([.example(start: at(10))])
        let meeting = link(.example(start: at(10)))
        let moved = CalendarEvent.example(start: at(14, day: 1))
        await reader.set([moved])
        await book.refresh()
        #expect(book.standing(of: meeting) == .moved(moved))
        #expect(week.meeting(meeting.id) == meeting)
        book.takeNewTime(moved, for: meeting.id)
        let taken = try #require(week.meeting(meeting.id))
        #expect(taken.start() == moved.start && taken.points == meeting.points && taken.kind == .oneToOne)
        #expect(book.standing(of: taken) == .same)
    }

    @Test func keepingTheOldTimeEndsTheQuestion() async throws {
        let (book, reader) = await ready([.example(start: at(10))])
        let meeting = link(.example(start: at(10)))
        let moved = CalendarEvent.example(start: at(14))
        await reader.set([moved])
        await book.refresh()
        book.keepOldTime(moved, for: meeting.id)
        let kept = try #require(week.meeting(meeting.id))
        #expect(kept.start() == at(10) && book.standing(of: kept) == .same)
    }

    @Test func aFarMoveIsStillFound() async {
        let (book, reader) = await ready([])
        let meeting = link(.example(start: at(10)))
        let far = CalendarEvent.example(start: at(10, day: 300))
        await reader.set([far])
        await book.refresh()
        #expect(book.standing(of: meeting) == .moved(far))
    }

    @Test func aVanishedEventLeavesTheMeetingAndItsPoints() async throws {
        let (book, reader) = await ready([.example(start: at(10))])
        let meeting = link(.example(start: at(10)))
        await reader.set([])
        await book.refresh()
        #expect(book.standing(of: meeting) == .gone)
        #expect(week.meeting(meeting.id) == meeting)
        book.unlink(meeting.id)
        let kept = try #require(week.meeting(meeting.id))
        #expect(kept.event == nil && kept.points == meeting.points && kept.minute == meeting.minute)
        #expect(book.standing(of: kept) == nil)
    }

    @Test func anUntickedCalendarSaysNothingAboutItsMeetings() async {
        let (book, _) = await ready([.example(start: at(10))])
        let meeting = link(.example(start: at(10)))
        await book.toggle("work")
        #expect(book.standing(of: meeting) == nil)
    }

    @Test func choicesLeaveOutWhatIsNoMeetingOrAlreadyOne() async {
        var allDay = CalendarEvent.example("all day", start: at(0, day: 1), minutes: 1440)
        allDay.isAllDay = true
        var declined = CalendarEvent.example("declined", start: at(12))
        declined.isDeclined = true
        let weekly = (0..<3).map { CalendarEvent.example("weekly", "Lab meeting", start: at(10, day: $0 * 7), occurrence: at(10, day: $0 * 7)) }
        let (book, _) = await ready([allDay, declined, .example("over", start: at(7)), .example("other", start: at(13))] + weekly)
        #expect(book.choices.map(\.series) == ["weekly", "other", "weekly", "weekly"])
        #expect(book.suggestions == [weekly[0]])
        #expect(week.meetingKeeper.items.isEmpty, "A suggestion adds nothing.")
        _ = link(weekly[0])
        #expect(book.suggestions == [weekly[1]])
        #expect(book.choices.count == 3)
    }

    // MARK: Erasing

    @Test func turningItOffForgetsEverythingButTheMeetings() async throws {
        let (book, reader) = await ready([.example(start: at(10))])
        let meeting = link(.example(start: at(10)))
        book.setLeftOut(book.planMeetings[0], true)
        #expect(book.turnOff())
        #expect(!book.isOn && book.ticked.isEmpty && book.leftOut.isEmpty && book.events.isEmpty && book.accounts.isEmpty)
        #expect(defaults.dictionaryRepresentation().keys.allSatisfy { !$0.hasPrefix("calendars.") })
        let kept = try #require(meetings.saved.first)
        #expect(kept.event == nil && kept.points == meeting.points && kept.start() == at(10))
        #expect(self.book(reader).isOn == false)
        await book.refresh()
        #expect(book.events.isEmpty)
    }

    @Test func aLinkThatCouldNotBeErasedIsNotCalledDone() async {
        let (book, _) = await ready([.example(start: at(10))])
        _ = link(.example(start: at(10)))
        meetings.isBroken = true
        #expect(!book.turnOff())
    }

    @Test func deletingTheAccountForgetsTheCalendarsToo() async throws {
        let (book, _) = await ready([.example(start: at(10))])
        _ = link(.example(start: at(10)))
        let shelf = ItemKeeper<Stock>(store: FakeItemStore<Stock>())
        let eraser = AccountEraser(
            keeper: ProfileKeeper(defaults: defaults), shelf: shelf,
            places: LocationBook(keeper: ItemKeeper(store: FakeItemStore<Location>()), holders: [shelf]), log: week.log,
            protocols: ItemKeeper(store: FakeItemStore<SavedProtocol>()), week: week, calendar: book, defaults: defaults)
        #expect(eraser.delete())
        #expect(!book.isOn && book.ticked.isEmpty)
        #expect(meetings.saved.count == 1 && meetings.saved[0].event == nil)
    }
}
