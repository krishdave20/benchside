import Foundation

/// Where the day is filled in from. Everything here belongs to another part of the app, and the plan
/// only looks at it, except that ticking a to-do ticks it there.
@MainActor struct DaySources {
    struct ToDo: Identifiable, Hashable {
        let id: UUID
        let words: String
        var doneAt: Date?
    }

    /// On the calendars the person ticked, and in My week.
    var meetings: () -> [PlanMeeting] = { [] }
    var toDos: () -> [ToDo] = { [] }
    var doneToDos: () -> [ToDo] = { [] }
    var setDone: (UUID, Bool) -> Void = { _, _ in }
    /// Those still to come.
    var reminders: (Date) -> [ReminderList.Alert] = { _ in [] }
    var timers: () -> TimerSet = { TimerSet() }
    var thaws: () -> ThawList = { ThawList() }
    /// Protocols pinned to the Bench.
    var pinned: () -> [UUID] = { [] }
}

extension DaySources {
    init(week: MyWeek, calendar: CalendarBook, reminders: ReminderBook, board: TimerBoard, defaults: UserDefaults = .standard) {
        meetings = {
            // One that came from a calendar is on it already.
            let own = week.comingMeetings.filter { $0.event == nil }.compactMap { meeting -> PlanMeeting? in
                guard let start = meeting.start() else { return nil }
                let id = "week \(meeting.id)"
                return PlanMeeting(
                    id: id, title: Copy.text("week.meeting.kind.\(meeting.kind.rawValue)"), start: start,
                    end: start.addingTimeInterval(Double(meeting.targetMinutes ?? 60) * 60), isLeftOut: calendar.leftOut[id] != nil)
            }
            return calendar.planMeetings + own
        }
        toDos = { week.openToDos.compactMap { entry in entry.note.map { ToDo(id: entry.id, words: $0.text) } } }
        doneToDos = {
            week.doneToDos.compactMap { entry in entry.note.map { ToDo(id: entry.id, words: $0.text, doneAt: week.mark(entry.id).doneAt) } }
        }
        setDone = { week.setDone($0, $1) }
        self.reminders = { reminders.list.alerts(after: $0) }
        timers = { board.timers }
        pinned = {
            PinList(defaults.string(forKey: PinList.key) ?? "").pins.compactMap { if case .savedProtocol(let id) = $0 { id } else { nil } }
        }
    }
}
