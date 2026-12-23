import Foundation

/// Something on the person's calendar that takes time in a plan.
struct PlanMeeting: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let start: Date
    let end: Date
    var isLeftOut = false
}

extension DayPlanner.Meetings {
    /// Whole seconds after `start`, with the ones left out taken away.
    init(_ meetings: [PlanMeeting], from start: Date, calendar: Calendar = .current) {
        times = meetings.filter { !$0.isLeftOut }.map { $0.range(from: start) }
        latestStart = { seconds in
            // The end of the day it would have begun on.
            let day = calendar.startOfDay(for: start.addingTimeInterval(Double(seconds)))
            let next = calendar.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86400)
            return Int(next.timeIntervalSince(start)) - 1
        }
    }
}

extension PlanMeeting {
    func range(from start: Date) -> Range<Int> {
        let from = Int(self.start.timeIntervalSince(start).rounded(.down))
        return from..<max(from, Int(end.timeIntervalSince(start).rounded(.up)))
    }
}

extension DayBook {
    /// The ones a plan has to go around. A protocol that was put on the calendar from the plan comes
    /// back as an event with its name, and must not get in its own way.
    static func meetings(_ all: [PlanMeeting], from start: Date, rows: [Row]) -> [PlanMeeting] {
        let names = Set(rows.map(\.name))
        return all.filter { $0.end > start && $0.end > $0.start && !names.contains($0.title) }
    }
}

extension DayBook.Day {
    /// The ones worth showing: until the plan ends, and at least for the rest of the day.
    var shownMeetings: [PlanMeeting] {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: start)) ?? start
        let end = max(tomorrow, date(plan.end))
        return meetings.filter { $0.start < end }
    }

    /// What this meeting gets in the way of, in spite of everything.
    func clashes(with meeting: PlanMeeting) -> [DayPlanner.Clash] {
        guard !meeting.isLeftOut else { return [] }
        let underWay = rows.filter { if case .underWay = $0.state { true } else { false } }.map(\.id)
        return plan.clashes(with: meeting.range(from: start), underWay: Set(underWay))
    }
}
