import Foundation
import Observation

/// The calendars somebody ticked, and what is on them. Off until they turn it on.
///
/// Events are kept in memory only. Saved are the switch, the ticks, and which events were left out
/// of the plan. Lab meetings save their own `EventLink`.
@MainActor @Observable final class CalendarBook {
    private(set) var isOn: Bool { didSet { defaults.set(isOn, forKey: Self.onKey) } }
    private(set) var ticked: Set<String> { didSet { defaults.set(ticked.sorted(), forKey: Self.tickedKey) } }
    /// Events that do not count in the plan, and when each is over.
    private(set) var leftOut: [String: Date] { didSet { defaults.set(leftOut, forKey: Self.leftOutKey) } }
    /// Nil until it has been looked up.
    private(set) var access: CalendarAccess?
    private(set) var accounts: [CalendarAccount] = []
    /// From today on, soonest first, from ticked calendars only.
    private(set) var events: [CalendarEvent] = []
    /// Where the event of a meeting is now, if it is not in `events`. Nil inside means it is gone.
    private var lookedUp: [LabMeeting.ID: CalendarEvent?] = [:]

    @ObservationIgnored let week: MyWeek
    @ObservationIgnored let now: () -> Date
    @ObservationIgnored private let reader: any CalendarReading
    @ObservationIgnored private let defaults: UserDefaults
    /// Goes up with each refresh and each change, so a slow answer to an old question is dropped.
    @ObservationIgnored private var turn = 0

    private static let onKey = "calendars.on"
    private static let tickedKey = "calendars.ticked"
    private static let leftOutKey = "calendars.leftOut"
    /// How many days ahead events are read.
    static let daysAhead = 60

    init(reader: any CalendarReading, week: MyWeek, defaults: UserDefaults = .standard, now: @escaping () -> Date = { .now }) {
        self.reader = reader
        self.week = week
        self.defaults = defaults
        self.now = now
        isOn = defaults.bool(forKey: Self.onKey)
        ticked = Set(defaults.stringArray(forKey: Self.tickedKey) ?? [])
        leftOut = defaults.dictionary(forKey: Self.leftOutKey) as? [String: Date] ?? [:]
    }

    /// On, but the iPhone does not let the app read.
    var isBlocked: Bool { isOn && access != nil && access != .full }

    // MARK: On and off

    /// The only place that asks for permission. Ticks nothing.
    func turnOn() async {
        isOn = true
        _ = await reader.askForAccess()
        await refresh()
    }

    /// Forgets the ticks, what was left out, and which event each meeting came from. The meetings
    /// stay. False if a meeting could not be saved.
    @discardableResult func turnOff() -> Bool {
        turn += 1
        isOn = false
        ticked = []
        leftOut = [:]
        for key in [Self.onKey, Self.tickedKey, Self.leftOutKey] { defaults.removeObject(forKey: key) }
        clear()
        accounts = []
        let linked = week.meetingKeeper.items.filter { $0.event != nil }
        for meeting in linked { week.change(meeting.id) { $0.event = nil } }
        return linked.isEmpty || week.meetingKeeper.notice != .notSaved
    }

    func toggle(_ calendar: CalendarInfo.ID) async {
        if ticked.remove(calendar) == nil { ticked.insert(calendar) }
        // Gone from the screens at once, before the calendars are read again.
        events.removeAll { !ticked.contains($0.calendar) }
        lookedUp = [:]
        await refresh()
    }

    // MARK: Reading

    /// Call when the app comes to the front and when the iPhone's calendars change.
    func refresh() async {
        guard isOn else { return }
        turn += 1
        let mine = turn
        let access = await reader.access()
        guard mine == turn else { return }
        self.access = access
        guard access == .full else {
            // Ticks stay, for when access comes back.
            clear()
            accounts = []
            return
        }
        let accounts = CalendarAccount.grouped(await reader.calendars())
        let today = Calendar.current.startOfDay(for: now())
        let events = await read(from: today, days: Self.daysAhead)
        var lookedUp: [LabMeeting.ID: CalendarEvent?] = [:]
        for meeting in checkedMeetings {
            guard let link = meeting.event, link.find(in: events) == nil else { continue }
            lookedUp.updateValue(await lookUp(link), forKey: meeting.id)
        }
        guard mine == turn else { return }
        // Only what changed, or every screen would draw again each time.
        if accounts != self.accounts { self.accounts = accounts }
        if events != self.events { self.events = events }
        if lookedUp != self.lookedUp { self.lookedUp = lookedUp }
        let current = leftOut.filter { $0.value > today }
        if current != leftOut { leftOut = current }
    }

    private func clear() {
        events = []
        lookedUp = [:]
    }

    private func read(from start: Date, days: Int) async -> [CalendarEvent] {
        guard !ticked.isEmpty, let end = Calendar.current.date(byAdding: .day, value: days, to: start) else { return [] }
        return await reader.events(from: start, to: end, in: ticked).sorted { ($0.start, $0.id) < ($1.start, $1.id) }
    }

    /// Looks further than `events`: three months either way, and anywhere for one that does not repeat.
    private func lookUp(_ link: EventLink) async -> CalendarEvent? {
        let from = Calendar.current.date(byAdding: .day, value: -90, to: link.start) ?? link.start
        if let near = link.find(in: await read(from: from, days: 180)) { return near }
        guard link.occurrence == nil, let far = await reader.event(link.series, in: ticked) else { return nil }
        return link.find(in: [far])
    }

    // MARK: Lab meetings

    enum Standing: Hashable {
        case same
        case moved(CalendarEvent)
        /// Deleted or canceled, or on a calendar that is no longer on the phone.
        case gone
    }

    /// How a meeting compares with its event. Nil if it has none, or if nobody can tell right now.
    func standing(of meeting: LabMeeting) -> Standing? {
        guard isOn, access == .full, let link = meeting.event, ticked.contains(link.calendar) else { return nil }
        let event: CalendarEvent
        if let found = link.find(in: events) {
            event = found
        } else if let answer = lookedUp[meeting.id] {
            guard let found = answer else { return .gone }
            event = found
        } else {
            return nil
        }
        return meeting.isOvertaken(by: event) ? .moved(event) : .same
    }

    func takeNewTime(_ event: CalendarEvent, for id: LabMeeting.ID) { week.change(id) { $0.take(event) } }
    func keepOldTime(_ event: CalendarEvent, for id: LabMeeting.ID) { week.change(id) { $0.ignoreMove(to: event) } }
    func unlink(_ id: LabMeeting.ID) { week.change(id) { $0.event = nil } }

    /// Events to choose a meeting from. Ones that already are a meeting are left out.
    var choices: [CalendarEvent] {
        let taken = Set(linkedMeetings.keys)
        return events.filter { $0.isMeeting && $0.end > now() && !taken.contains($0.id) }
    }

    /// The next few whose title says lab meeting, and only the next one of each that repeats.
    var suggestions: [CalendarEvent] {
        var seen: Set<String> = []
        return Array(choices.filter { $0.soundsLikeLabMeeting && seen.insert($0.series).inserted }.prefix(3))
    }

    /// The meeting made from each event, by the event's id.
    var linkedMeetings: [CalendarEvent.ID: LabMeeting] {
        week.meetingKeeper.items.reduce(into: [:]) { found, meeting in
            if let event = meeting.event?.find(in: events) { found[event.id] = meeting }
        }
    }

    /// The ones to come, and any from the last week whose event may have been put off.
    private var checkedMeetings: [LabMeeting] {
        let from = CalendarDay(now().addingTimeInterval(-7 * 86400))
        return week.meetingKeeper.items.filter { $0.day >= from && $0.event.map { ticked.contains($0.calendar) } == true }
    }

    // MARK: The plan for the day

    /// Everything that could block the plan. The ones left out are in it too, to put them back.
    var planMeetings: [PlanMeeting] {
        guard isOn else { return [] }
        return events.filter(\.isBusy).map {
            PlanMeeting(id: $0.id, title: $0.title, start: $0.start, end: $0.end, isLeftOut: leftOut[$0.id] != nil)
        }
    }

    func setLeftOut(_ meeting: PlanMeeting, _ isLeftOut: Bool) { leftOut[meeting.id] = isLeftOut ? meeting.end : nil }
}
