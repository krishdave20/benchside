import Foundation
import Testing

@testable import Benchside

struct NextTodayTests {
    private let zone = TimeZone.gmt
    private let now: Date
    private let day: CalendarDay

    init() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        now = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 4, hour: 10)))
        day = try WeekFixtures.day(2026, 3, 4)
    }

    private func meeting(at minute: Int?, on day: CalendarDay? = nil) -> LabMeeting {
        var meeting = LabMeeting(day: day ?? self.day)
        meeting.minute = minute
        return meeting
    }

    private func next(_ meetings: [LabMeeting] = [], _ reminder: (words: String, at: Date)? = nil, toDos: Int = 0) -> NextToday? {
        NextToday(meetings: meetings, reminder: reminder, toDos: toDos, now: now, zone: zone)
    }

    @Test func nothingIsNothing() throws {
        #expect(next() == nil)
        #expect(next([meeting(at: 9 * 60), meeting(at: 15 * 60, on: try WeekFixtures.day(2026, 3, 5))]) == nil, "over, or tomorrow")
        #expect(next([], ("Plates", now.addingTimeInterval(20 * 3600))) == nil)
    }

    @Test func theSoonestOneIsShown() {
        let (late, open) = (meeting(at: 15 * 60), meeting(at: nil))
        let soon = (words: "Plates", at: now.addingTimeInterval(3600))
        #expect(next([open, late], soon, toDos: 2) == .reminder("Plates", at: soon.at))
        #expect(next([open, late], toDos: 2) == .meeting(late))
        #expect(next([open], toDos: 2) == .meeting(open))
        #expect(next(toDos: 2) == .toDos(2))
        #expect(next(toDos: 2)?.words == "2 to-dos")
        #expect(next([open])?.words == "Presenting at lab meeting, today")
    }
}
