import Foundation

/// Ties a lab meeting to an event in the person's calendar. Only what is needed to find it again:
/// never its title, guests, notes or place.
///
/// Saved as JSON inside `LabMeeting`. New properties have to be optional.
struct EventLink: Hashable, Codable, Sendable {
    let calendar: String
    let series: String
    var external: String?
    /// Which one, if the event repeats.
    var occurrence: Date?
    /// The start the person last agreed to, or chose to ignore.
    var start: Date

    init(_ event: CalendarEvent) {
        calendar = event.calendar
        series = event.series
        external = event.external
        occurrence = event.occurrence
        start = event.start
    }

    /// The same event as it is now. Nil if it is not among these or was canceled.
    ///
    /// For a repeating event this is the same time around, wherever that one was moved to. If the
    /// whole series was moved to another hour, it is the one on the same day. The next one along is
    /// never taken for it, because that is a different meeting.
    func find(in events: [CalendarEvent], zone: TimeZone = .current) -> CalendarEvent? {
        let same = events.filter { !$0.isCanceled && isSameSeries($0) }
            // An invitation can be in two calendars at once.
            .sorted { ($0.calendar == calendar ? 0 : 1, $0.start) < ($1.calendar == calendar ? 0 : 1, $1.start) }
        guard let occurrence else {
            // One that has started to repeat since then: the one on that day.
            return same.first { $0.occurrence == nil } ?? same.first { isSameDay($0.occurrence, start, zone) }
        }
        return same.first { $0.occurrence == occurrence }
            ?? same.first { isSameDay($0.occurrence, occurrence, zone) }
            // One that no longer repeats.
            ?? same.first { $0.occurrence == nil && isSameDay($0.start, occurrence, zone) }
    }

    private func isSameSeries(_ event: CalendarEvent) -> Bool {
        event.series == series || (external != nil && event.external == external)
    }

    private func isSameDay(_ a: Date?, _ b: Date, _ zone: TimeZone) -> Bool {
        a.map { CalendarDay($0, in: zone) == CalendarDay(b, in: zone) } ?? false
    }
}

extension LabMeeting {
    /// Takes the day and the time from an event. The kind and the points stay.
    mutating func take(_ event: CalendarEvent, in zone: TimeZone = .current) {
        day = CalendarDay(event.start, in: zone)
        setTime(event.start, in: zone)
        self.event = EventLink(event)
    }

    /// Leaves the meeting as it is, and does not ask about this time again.
    mutating func ignoreMove(to event: CalendarEvent) { self.event = EventLink(event) }

    /// True if the event has another time now, and the meeting does not have that time already.
    func isOvertaken(by event: CalendarEvent, in zone: TimeZone = .current) -> Bool {
        guard let link = self.event, link.start != event.start else { return false }
        var moved = self
        moved.take(event, in: zone)
        return (moved.day, moved.minute) != (day, minute)
    }
}
