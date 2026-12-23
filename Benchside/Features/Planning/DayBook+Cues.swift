import Foundation

/// A moment in the day worth a word, before it has any words.
struct DayCue: Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        /// A session began: what is on for today, and what was left open earlier.
        case wayIn(planned: [String], open: [String])
        /// A protocol is planned to begin soon.
        case starts(String, at: Date)
        /// Something to get ready for a protocol that has not begun.
        case ready(PrepPlanner.Need, for: String)
        /// A session ended: what is still going, then the person's own list.
        case headingOut([LooseEnd], list: [String])
    }

    /// The same for the same moment, so nothing is said twice.
    let id: String
    let kind: Kind
    let due: Date
    let expires: Date
}

extension DayBook {
    /// How long a word about coming or going stays fresh.
    private static let fresh: TimeInterval = 10 * 60
    /// How early to say that something in the plan is about to begin.
    private static let early: TimeInterval = 5 * 60

    func cues(session: Session?, last: Session?, timers: TimerSet, leaving: LeavingList, leads: ReadyLeads, at date: Date) -> [DayCue] {
        [session.flatMap(wayIn), session == nil ? last.flatMap { headingOut($0, timers, leaving, at: date) } : nil].compactMap(\.self)
            + coming(at: date, leads)
    }

    private func wayIn(_ session: Session) -> DayCue? {
        let rows = rows
        let isToday = Calendar.current.isDate(plan.startsAt, inSameDayAs: session.startedAt)
        let planned = isToday ? rows.filter { $0.state == .waiting }.map(\.name) : []
        // Begun before the session, whether or not it is in the plan.
        let open = desk.underWay.filter { $0.run.startedAt < session.startedAt }.map(\.name)
        guard !planned.isEmpty || !open.isEmpty else { return nil }
        return DayCue(
            id: "day.in.\(session.id)", kind: .wayIn(planned: planned, open: open), due: session.startedAt,
            expires: session.startedAt.addingTimeInterval(Self.fresh))
    }

    private func headingOut(_ session: Session, _ timers: TimerSet, _ leaving: LeavingList, at date: Date) -> DayCue? {
        guard let ended = session.endedAt else { return nil }
        let ends = Session.looseEnds(timers, at: date)
        guard !ends.isEmpty || !leaving.items.isEmpty else { return nil }
        return DayCue(
            id: "day.out.\(session.id)", kind: .headingOut(ends, list: leaving.items.map(\.words)), due: ended,
            expires: ended.addingTimeInterval(Self.fresh))
    }

    /// Only what is tied to a set time or to work under way. A protocol that could begin right now has no
    /// moment of its own: it waits for the person, and would be announced again every minute. Runs under
    /// way are left to the page that follows them.
    private func coming(at date: Date, _ leads: ReadyLeads) -> [DayCue] {
        let day = day(at: date)
        let tied = day.rows.filter { row in
            row.state == .waiting && row.placed.first.map { day.date($0.start).timeIntervalSince(date) > 60 } ?? false
        }
        let starts = tied.compactMap { row -> DayCue? in
            guard let start = row.placed.first.map({ day.date($0.start) }) else { return nil }
            return DayCue(
                id: "day.start.\(moment(row))", kind: .starts(row.name, at: start),
                due: start.addingTimeInterval(-Self.early), expires: start)
        }
        let names = Dictionary(uniqueKeysWithValues: tied.map { ($0.id, $0) })
        let ready = prep(day, at: date, leads: leads).groups.flatMap(\.self).compactMap { item -> DayCue? in
            guard let row = names[item.need.job], let step = item.need.step else { return nil }
            let due = day.date(item.at)
            return DayCue(
                id: "day.ready.\(moment(row)).\(item.need.ahead.id)", kind: .ready(item.need, for: row.name),
                due: due, expires: max(day.date(step.lowerBound), due.addingTimeInterval(60)))
        }
        return starts + ready
    }

    /// Changes if the person moves it, because that is a new thing to say.
    private func moment(_ row: Row) -> String {
        "\(row.id).\(Int((row.notBefore ?? plan.startsAt).timeIntervalSinceReferenceDate))"
    }
}
