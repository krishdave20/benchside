import Foundation
import Testing

@testable import Benchside

@Suite struct CalendarEventTests {
    private let start = ProtocolFixtures.start

    @Test func onlyTimedBusyEventsBlock() {
        var event = CalendarEvent.example(start: start)
        #expect(event.isBusy && event.isMeeting)
        event.isFree = true
        #expect(!event.isBusy && event.isMeeting, "Marked free, it can still be a lab meeting.")
        let changes: [WritableKeyPath<CalendarEvent, Bool>] = [\.isAllDay, \.isCanceled, \.isDeclined]
        for change in changes {
            var event = CalendarEvent.example(start: start)
            event[keyPath: change] = true
            #expect(!event.isBusy && !event.isMeeting)
        }
        #expect(!CalendarEvent.example(start: start, minutes: 0).isBusy)
    }

    @Test(arguments: ["Lab meeting", "LAB MEETING (room change)", "weekly lab-meeting", "Group meeting", "1:1", "One-to-one", "Lab mtg"])
    func theseSoundLikeOne(title: String) {
        #expect(CalendarEvent.example("a", title, start: start).soundsLikeLabMeeting)
    }

    @Test(arguments: ["Collab meeting", "Lab meetings policy", "Lab", "Meeting", "Labour", "11:15 dentist", "", "Lab safety meeting"])
    func theseDoNot(title: String) {
        #expect(!CalendarEvent.example("a", title, start: start).soundsLikeLabMeeting)
    }

    @Test func calendarsAreGroupedByAccountAndNotByItsName() {
        let calendars = [
            CalendarInfo(id: "1", name: "Work", account: "Google", accountID: "b"),
            CalendarInfo(id: "2", name: "Home", account: "Google", accountID: "a"),
            CalendarInfo(id: "3", name: "Family", account: "Google", accountID: "b"),
        ]
        let accounts = CalendarAccount.grouped(calendars)
        #expect(accounts.map(\.id) == ["a", "b"])
        #expect(accounts[1].calendars.map(\.name) == ["Family", "Work"])
    }

    @Test func oneMovedTimeStillBelongsToItsSeries() {
        #expect(EventKitReader.series("AB:CD/RID=790000000") == "AB:CD")
        #expect(EventKitReader.series("AB:CD") == "AB:CD")
    }
}

@Suite struct EventLinkTests {
    private let berlin = TimeZone(identifier: "Europe/Berlin")!
    private let newYork = TimeZone(identifier: "America/New_York")!

    private func date(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0, _ zone: TimeZone) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    /// Mondays at 10 in Berlin, over the night of 29 March when the clocks go forward.
    private var mondays: [CalendarEvent] {
        [(3, 16), (3, 23), (3, 30), (4, 6)].map { month, day in
            let start = date(month, day, 10, 0, berlin)
            return .example("weekly", "Lab meeting", start: start, occurrence: start, external: "server")
        }
    }

    @Test func aRepeatingEventIsLinkedToOneOfItsTimes() {
        for event in mondays { #expect(EventLink(event).find(in: mondays.reversed(), zone: berlin) == event) }
    }

    @Test func theClockChangeIsNotAMove() throws {
        let events = mondays
        #expect(events[2].start.timeIntervalSince(events[1].start) == 7 * 86400 - 3600)
        var meeting = LabMeeting(day: try WeekFixtures.day(2026, 1, 1))
        for event in events {
            meeting.take(event, in: berlin)
            #expect(meeting.minute == 600)
            #expect(meeting.start(in: berlin) == event.start)
            #expect(!meeting.isOvertaken(by: event, in: berlin))
        }
    }

    @Test func oneThatMovedToAnotherDayIsFollowed() {
        var events = mondays
        let link = EventLink(events[1])
        let old = events[1]
        // Put off until the same day as the next one.
        events[1] = .example("weekly", start: date(3, 30, 15, 0, berlin), occurrence: old.occurrence, external: "server")
        #expect(link.find(in: events, zone: berlin) == events[1])
        #expect(EventLink(events[2]).find(in: events, zone: berlin) == events[2])
    }

    @Test func aSeriesMovedToAnotherHourIsFollowedOnTheSameDay() {
        let link = EventLink(mondays[1])
        let later = mondays.map { event in
            let start = event.start.addingTimeInterval(3600)
            return CalendarEvent.example("weekly", start: start, occurrence: start, external: "server")
        }
        #expect(link.find(in: later, zone: berlin) == later[1])
    }

    @Test func theNextOneIsNeverTakenForOneThatWasDeleted() {
        var events = mondays
        let link = EventLink(events.remove(at: 1))
        #expect(link.find(in: events, zone: berlin) == nil)
        var canceled = mondays
        canceled[1].isCanceled = true
        #expect(link.find(in: canceled, zone: berlin) == nil)
    }

    @Test func aFreshSyncIsSurvivedThroughTheServersName() {
        let event = mondays[0]
        let synced = CalendarEvent.example("new", start: event.start, occurrence: event.occurrence, external: "server")
        #expect(EventLink(event).find(in: [synced], zone: berlin) == synced)
        let other = CalendarEvent.example("new", start: event.start, occurrence: event.occurrence)
        #expect(EventLink(.example("old", start: event.start)).find(in: [other], zone: berlin) == nil, "No name is not a match.")
    }

    @Test func theCopyOnTheSameCalendarWins() {
        let event = CalendarEvent.example("a", start: date(3, 16, 10, 0, berlin), external: "server")
        let copy = CalendarEvent.example("b", calendar: "home", start: event.start, external: "server")
        #expect(EventLink(event).find(in: [copy, event], zone: berlin) == event)
    }

    @Test func theDayIsTheOneWhereThePhoneIs() throws {
        // Nine in the evening in New York is the next day in Berlin.
        let event = CalendarEvent.example(start: date(1, 12, 21, 0, newYork))
        var meeting = LabMeeting(day: try WeekFixtures.day(2026, 1, 1))
        meeting.take(event, in: newYork)
        #expect(meeting.day == (try WeekFixtures.day(2026, 1, 12)) && meeting.minute == 21 * 60)
        meeting.take(event, in: berlin)
        #expect(meeting.day == (try WeekFixtures.day(2026, 1, 13)) && meeting.minute == 3 * 60)
    }

    @Test func aMoveIsOfferedOnceAndChangesNothingByItself() throws {
        let event = CalendarEvent.example(start: date(1, 12, 10, 0, berlin))
        let moved = CalendarEvent.example(start: date(1, 13, 11, 30, berlin))
        var meeting = LabMeeting(kind: .oneToOne, day: try WeekFixtures.day(2026, 1, 1))
        meeting.add(.init(.need, "which ladder?"))
        meeting.take(event, in: berlin)
        #expect(!meeting.isOvertaken(by: event, in: berlin) && meeting.isOvertaken(by: moved, in: berlin))
        var kept = meeting
        kept.ignoreMove(to: moved)
        #expect(kept.day == meeting.day && kept.minute == 600 && !kept.isOvertaken(by: moved, in: berlin))
        meeting.take(moved, in: berlin)
        #expect(meeting.minute == 690 && meeting.kind == .oneToOne && meeting.points.count == 1)
        #expect(!meeting.isOvertaken(by: moved, in: berlin))
    }

    @Test func aMeetingThatHasTheNewTimeAlreadyIsNotAskedAbout() throws {
        var meeting = LabMeeting(day: try WeekFixtures.day(2026, 1, 1))
        meeting.take(.example(start: date(1, 12, 10, 0, berlin)), in: berlin)
        meeting.minute = 660
        #expect(!meeting.isOvertaken(by: .example(start: date(1, 12, 11, 0, berlin)), in: berlin))
    }

    /// The file keeps what finds the event again, and nothing about it.
    @Test func onlyTheLinkIsSaved() throws {
        var meeting = LabMeeting(day: try WeekFixtures.day(2026, 1, 1))
        meeting.take(.example("series-id", "Very private title", start: date(1, 12, 10, 0, berlin)), in: berlin)
        let data = try JSONEncoder().encode(meeting)
        #expect(!String(decoding: data, as: UTF8.self).contains("private"))
        #expect(try JSONDecoder().decode(LabMeeting.self, from: data) == meeting)
    }

    /// A meeting saved before calendars existed. If this fails, change the code and never the text.
    @Test func meetingsFromBeforeStillOpen() throws {
        let saved = #"{"id":"00000000-0000-0000-0000-000000000001","kind":"update","day":{"year":2026,"month":1,"day":12},"hiddenGaps":[],"points":[]}"#
        let meeting = try JSONDecoder().decode(LabMeeting.self, from: Data(saved.utf8))
        #expect(meeting.event == nil && meeting.kind == .update)
    }

    /// The format of the first link. If this fails, change the code and never the text.
    @Test func savedLinksStillOpen() throws {
        let saved = #"{"calendar":"c","series":"s","start":800000000}"#
        let link = try JSONDecoder().decode(EventLink.self, from: Data(saved.utf8))
        #expect(link.start == ProtocolFixtures.start && link.occurrence == nil && link.external == nil)
    }
}
