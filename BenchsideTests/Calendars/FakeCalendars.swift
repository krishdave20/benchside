import Foundation

@testable import Benchside

/// Made-up calendars. None of them is a real person's or lab's.
actor FakeCalendars: CalendarReading {
    private var state: CalendarAccess
    /// What the person answers when the iPhone asks.
    private let answer: CalendarAccess
    private var shelf: [CalendarInfo] = []
    private var all: [CalendarEvent] = []
    private(set) var timesAsked = 0
    private(set) var timesRead = 0
    /// Every set of calendars that events were asked from.
    private(set) var readFrom: [Set<String>] = []

    init(_ access: CalendarAccess = .notAsked, answer: CalendarAccess = .full, calendars: [CalendarInfo] = [], events: [CalendarEvent] = []) {
        state = access
        self.answer = answer
        shelf = calendars
        all = events
    }

    func set(_ access: CalendarAccess) { state = access }
    func set(_ events: [CalendarEvent]) { all = events }

    func access() -> CalendarAccess { state }
    func askForAccess() -> CalendarAccess {
        timesAsked += 1
        if state == .notAsked { state = answer }
        return state
    }
    func calendars() -> [CalendarInfo] {
        timesRead += 1
        return state == .full ? shelf : []
    }
    func events(from start: Date, to end: Date, in calendars: Set<String>) -> [CalendarEvent] {
        readFrom.append(calendars)
        guard state == .full else { return [] }
        return all.filter { calendars.contains($0.calendar) && $0.start < end && $0.end > start }
    }
    func event(_ series: String, in calendars: Set<String>) -> CalendarEvent? {
        state == .full ? all.first { $0.series == series && calendars.contains($0.calendar) } : nil
    }
}

extension CalendarEvent {
    static func example(
        _ series: String = "event", _ title: String = "Seminar", calendar: String = "work", start: Date, minutes: Double = 60,
        occurrence: Date? = nil, external: String? = nil
    ) -> CalendarEvent {
        CalendarEvent(
            calendar: calendar, series: series, external: external, occurrence: occurrence, title: title, start: start,
            end: start.addingTimeInterval(minutes * 60))
    }
}
