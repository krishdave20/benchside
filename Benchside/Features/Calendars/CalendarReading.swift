import EventKit
import Foundation

/// Where calendars are read. It has no way to add, change or delete anything.
protocol CalendarReading: Sendable {
    func access() async -> CalendarAccess
    /// Shows the iPhone's own question the first time. After that it only returns the answer.
    func askForAccess() async -> CalendarAccess
    func calendars() async -> [CalendarInfo]
    /// Everything that overlaps this time, from these calendars only.
    func events(from start: Date, to end: Date, in calendars: Set<String>) async -> [CalendarEvent]
    /// An event that does not repeat, wherever it was moved to.
    func event(_ series: String, in calendars: Set<String>) async -> CalendarEvent?
}

/// Reads the iPhone's own calendars, which include Google and Outlook if those accounts are on the
/// phone. An actor keeps the store to one task at a time and the reading off the main thread.
actor EventKitReader: CalendarReading {
    /// Made only when it is needed, which is never for somebody who leaves calendars off.
    private lazy var store = EKEventStore()

    func access() -> CalendarAccess {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .notDetermined: .notAsked
        case .fullAccess: .full
        case .writeOnly: .addOnly
        case .restricted: .restricted
        default: .denied
        }
    }

    func askForAccess() async -> CalendarAccess {
        guard access() == .notAsked || access() == .addOnly else { return access() }
        await withCheckedContinuation { done in
            // The answer is read below, so there is only one place that decides what it means.
            store.requestFullAccessToEvents { _, _ in done.resume() }
        }
        // What the store looked up before the answer was empty.
        store.reset()
        return access()
    }

    func calendars() -> [CalendarInfo] {
        // Reading with "Add Events Only" would make the iPhone ask again out of nowhere.
        guard access() == .full else { return [] }
        return store.calendars(for: .event).map {
            CalendarInfo(
                id: $0.calendarIdentifier, name: $0.title, account: $0.source?.title ?? "",
                accountID: $0.source?.sourceIdentifier ?? "")
        }
    }

    func events(from start: Date, to end: Date, in calendars: Set<String>) -> [CalendarEvent] {
        guard access() == .full else { return [] }
        let chosen = store.calendars(for: .event).filter { calendars.contains($0.calendarIdentifier) }
        // To EventKit, no calendars means all of them.
        guard !chosen.isEmpty else { return [] }
        return store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: chosen)).compactMap(read)
    }

    func event(_ series: String, in calendars: Set<String>) -> CalendarEvent? {
        guard access() == .full, let found = store.event(withIdentifier: series),
            calendars.contains(found.calendar?.calendarIdentifier ?? "")
        else { return nil }
        return read(found)
    }

    private func read(_ event: EKEvent) -> CalendarEvent? {
        guard let id = event.eventIdentifier, let start = event.startDate, let end = event.endDate,
            let calendar = event.calendar?.calendarIdentifier
        else { return nil }
        let repeats = event.hasRecurrenceRules || event.isDetached
        return CalendarEvent(
            calendar: calendar, series: Self.series(id), external: event.calendarItemExternalIdentifier.map(Self.series),
            occurrence: repeats ? event.occurrenceDate : nil, title: event.title ?? "", start: start, end: end,
            isAllDay: event.isAllDay, isFree: event.availability == .free, isCanceled: event.status == .canceled,
            isDeclined: isDeclined(event))
    }

    /// EventKit keeps the person's own reply in the list of guests and nowhere else. This looks for
    /// their own entry and reads its reply. No name or address is read, and nothing else is kept.
    private func isDeclined(_ event: EKEvent) -> Bool {
        event.hasAttendees && event.attendees?.first { $0.isCurrentUser }?.participantStatus == .declined
    }

    /// One moved time of a repeating event can have an ending such as "/RID=790000000" on its
    /// identifier. Without it, all of them have the same one, and `occurrence` tells them apart.
    static func series(_ identifier: String) -> String {
        identifier.range(of: "/RID=").map { String(identifier[..<$0.lowerBound]) } ?? identifier
    }
}
