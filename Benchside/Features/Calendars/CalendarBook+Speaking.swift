import Foundation

/// What is next on the calendar, for "Erlen speaks up". One place elsewhere decides whether it is said.
extension CalendarBook: SpokenUpdateSource {
    /// How long before the start it is worth saying.
    static let notice: TimeInterval = 10 * 60

    /// One line for each thing in the next day that takes time in the plan.
    ///
    /// Other people may hear it, so it never has the title. A meeting the person made in the app is
    /// called by its kind.
    var spokenUpdates: [SpokenUpdate] {
        guard isOn else { return [] }
        let now = now()
        let linked = linkedMeetings
        return events.filter { $0.isBusy && $0.start > now && $0.start < now + 86400 && leftOut[$0.id] == nil }.map { event in
            let time = event.start.formatted(date: .omitted, time: .shortened)
            let text = linked[event.id].map { Copy.text("calendar.said.meeting", Copy.text("week.meeting.kind.\($0.kind.rawValue)"), time) }
                ?? Copy.text("calendar.said.other", time)
            return SpokenUpdate(
                // One that was moved is a new thing to say.
                id: "calendar.\(event.id).\(Int(event.start.timeIntervalSinceReferenceDate))", topic: .reminder,
                due: event.start.addingTimeInterval(-Self.notice), expires: event.start, text: text)
        }
    }
}
