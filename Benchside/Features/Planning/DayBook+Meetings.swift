import Foundation

extension DayBook {
    /// The ones a plan has to go around. A protocol that was put on the calendar from the plan comes
    /// back as an event with its name, and must not get in its own way.
    static func meetings(_ all: [PlanMeeting], from start: Date, rows: [Row]) -> [PlanMeeting] {
        let names = Set(rows.map(\.name))
        return all.filter { $0.end > start && $0.end > $0.start && !names.contains($0.title) }
    }
}

extension DayBook.Day {
    /// Until the plan ends, and at least for the rest of the day.
    var shownMeetings: [PlanMeeting] {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: start)) ?? start
        let end = max(tomorrow, date(plan.end))
        return meetings.filter { $0.start < end }
    }

    /// What this meeting gets in the way of, in spite of everything.
    func clashes(with meeting: PlanMeeting) -> [DayPlanner.Clash] {
        guard !meeting.isLeftOut else { return [] }
        return plan.clashes(with: meeting.range(from: start), underWay: Set(rows.filter(\.isUnderWay).map(\.id)))
    }
}
