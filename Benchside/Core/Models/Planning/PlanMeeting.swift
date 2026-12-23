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
