import Foundation

/// Everything in the record that could go into a meeting. The person picks. Nothing here is sorted
/// into good or bad: what was seen is every plain note, in the words it was written in. A brain
/// dump stays private, and only what was sorted out of it is offered.
struct MeetingMaterial: Hashable, Sendable {
    struct Item: Identifiable, Hashable, Sendable {
        enum What: Hashable, Sendable {
            case session(Session)
            /// A protocol that is not finished, or one that no session here tells about.
            case run(FollowedRun)
            /// A note or a single value.
            case entry(LogEntry)
        }

        let section: LabMeeting.Section
        let what: What
        let source: LabMeeting.Source
        let at: Date

        var id: LabMeeting.Source { source }
    }

    /// By section, oldest first.
    let items: [Item]

    /// Sessions, notes and values count from `since`. Whatever is still open counts however old it is.
    init(
        sessions: [Session], notes: [LogEntry], runs: [FollowedRun], since: Date, until: Date,
        mark: (LogEntry.ID) -> NoteMark
    ) {
        var home: [LogEntry.ID: Session.ID] = [:]
        for session in sessions { for entry in session.entries { home[entry.id] = session.id } }
        func item(_ section: LabMeeting.Section, _ entry: LogEntry, at date: Date? = nil) -> Item {
            Item(section: section, what: .entry(entry), source: .init(entry: entry.id, session: home[entry.id]), at: date ?? entry.at)
        }
        func isNew(_ date: Date) -> Bool { since <= date && date <= until }

        let told = sessions.filter { isNew($0.startedAt) && $0.entries.contains { !$0.isNote } }
        var found = told.map { Item(section: .did, what: .session($0), source: .init(session: $0.id), at: $0.startedAt) }
        for entry in sessions.flatMap(\.entries) where isNew(entry.at) {
            if case .reading = entry.content { found.append(item(.did, entry)) }
        }
        for entry in notes {
            guard let tags = entry.note?.tags else { continue }
            let mark = mark(entry.id)
            if tags.contains(.question) {
                if !mark.isDone { found.append(item(.need, entry)) }
            } else if tags.contains(.toDo) {
                if let done = mark.doneAt {
                    if isNew(done) { found.append(item(.did, entry, at: done)) }
                } else {
                    found.append(item(.next, entry))
                }
            } else if tags.contains(.idea) {
                if isNew(entry.at) { found.append(item(.next, entry)) }
            } else if !tags.contains(.dump), isNew(entry.at) {
                found.append(item(.saw, entry))
            }
        }
        found += runs.filter { !$0.run.isEnded }
            .map { Item(section: .next, what: .run($0), source: .init(run: $0.id), at: $0.run.startedAt) }
        let inside = Set(told.flatMap(\.runs))
        for item in runs where item.hasRecord && !inside.contains(item.id) {
            guard let ended = item.run.endedAt, isNew(ended) else { continue }
            found.append(Item(section: .did, what: .run(item), source: .init(run: item.id), at: ended))
        }
        items = LabMeeting.Section.allCases.flatMap { section in
            found.filter { $0.section == section }.sorted { $0.at < $1.at }
        }
    }

    func items(in section: LabMeeting.Section) -> [Item] { items.filter { $0.section == section } }
}
