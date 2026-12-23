import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct CalendarAloudTests {
    @Test func whatIsSaidAloudHasNoTitle() async throws {
        // Nine in the morning, on the phone's own clock.
        let morning = try WeekFixtures.day(2026, 1, 12).date().addingTimeInterval(-3 * 3600)
        func at(_ hours: Double, day: Int = 0) -> Date { morning.addingTimeInterval((hours - 9) * 3600 + Double(day) * 86400) }
        let defaults = try #require(UserDefaults(suiteName: "calendars.aloud.\(UUID())"))
        let week = MyWeek(
            log: SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { morning }),
            marks: FakeItemStore<NoteMark>(), meetings: FakeItemStore<LabMeeting>(), drafts: FakeItemStore<MethodsDraft>(),
            defaults: defaults, now: { morning })
        let one = CalendarEvent.example("one", "Very private", start: at(10))
        var free = CalendarEvent.example("free", start: at(13))
        free.isFree = true
        let reader = FakeCalendars(
            calendars: [CalendarInfo(id: "work", name: "Work", account: "Exchange", accountID: "x")],
            events: [one, free, .example("two", "Also private", start: at(14)), .example("later", start: at(10, day: 3))])
        let book = CalendarBook(reader: reader, week: week, defaults: defaults, now: { morning })
        #expect(book.spokenUpdates.isEmpty)
        await book.turnOn()
        await book.toggle("work")
        var meeting = LabMeeting(kind: .oneToOne, day: CalendarDay(morning))
        meeting.take(one)
        week.put(meeting)

        let updates = book.spokenUpdates
        #expect(updates.count == 2)
        #expect(updates.allSatisfy { !$0.text.contains("rivate") && !$0.text.contains("calendar.said") && !$0.text.contains("%") })
        #expect(updates[0].text.hasPrefix(Copy.text("week.meeting.kind.oneToOne")))
        #expect(updates[0].topic == .reminder)
        #expect(!updates[0].isCurrent(at: at(9.5)) && updates[0].isCurrent(at: at(9.9)) && !updates[0].isCurrent(at: at(10)))
        book.setLeftOut(try #require(book.planMeetings.last { $0.title == "Also private" }), true)
        #expect(book.spokenUpdates.map(\.id) == [updates[0].id])
        book.turnOff()
        #expect(book.spokenUpdates.isEmpty)
    }
}
