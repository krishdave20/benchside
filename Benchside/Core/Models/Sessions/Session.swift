import Foundation

/// One stretch at the bench, and everything that happened in it.
///
/// There is no clock in here, as in `TimerRun`. Every change takes the date it happened.
struct Session: Identifiable, Hashable, Codable, Sendable {
    enum Problem: Error, Hashable {
        case ended, emptyNote, unknownEntry
        /// A number that is infinite or not a number. It cannot be saved, and would stop the
        /// rest of the session from being saved with it.
        case badValue
    }

    /// This app's own choice of when to ask if a session was forgotten.
    static let quietLimit: TimeInterval = 6 * 60 * 60

    let id: UUID
    let startedAt: Date
    private(set) var endedAt: Date?
    /// Oldest first.
    private(set) var entries: [LogEntry] = []
    /// When someone last said they were still at the bench.
    private(set) var confirmedAt: Date?
    /// Nil shows the date instead.
    private(set) var title: String?
    /// Timers with a deleted entry. Without this the same line would be written down again while
    /// the timer is still on the board. Optional, so sessions saved before it can be read.
    private(set) var forgottenTimers: Set<TimerRun.ID>?
    /// Its divider in the Notebook. Nil is a loose page, and so is every session from before topics.
    private(set) var topic: UUID?
    private var topicChosen: Bool?

    init(id: UUID = UUID(), startedAt: Date) {
        self.id = id
        self.startedAt = startedAt
    }

    subscript(id: LogEntry.ID) -> LogEntry? { entries.first { $0.id == id } }

    var isEnded: Bool { endedAt != nil }
    /// The person put it where it is, so nothing else may move it.
    var isTopicChosen: Bool { topicChosen ?? false }

    /// The last thing known to have happened.
    var lastActivity: Date { [startedAt, entries.last?.at, confirmedAt].compactMap(\.self).max() ?? startedAt }

    func duration(at date: Date) -> TimeSpan {
        TimeSpan(max(0, (endedAt ?? date).timeIntervalSince(startedAt)), .seconds)
    }

    // MARK: Changing

    /// Notes can still be added after the end. Nothing else can.
    mutating func add(_ entry: LogEntry) throws {
        if isEnded, !entry.isNote { throw Problem.ended }
        try Self.check(entry.content)
        insert(entry)
    }

    private mutating func insert(_ entry: LogEntry) {
        // A timer that ran out while the app was closed is written down late, so the place in the
        // list goes by the date.
        let index = entries.lastIndex { $0.at <= entry.at }.map { $0 + 1 } ?? 0
        entries.insert(entry, at: index)
    }

    /// Changes an entry, and keeps what it said before.
    mutating func correct(_ id: LogEntry.ID, to content: LogEntry.Content, at date: Date) throws {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { throw Problem.unknownEntry }
        try Self.check(content)
        entries[index].correct(to: content, at: date)
    }

    /// An entry that was taken out, and what it takes to put it back.
    struct Removed: Hashable, Sendable {
        let entry: LogEntry
        /// The timer this removal made the session forget.
        fileprivate let forgot: TimerRun.ID?
    }

    /// Takes out an entry, with everything it said before. The timer it was about keeps running.
    mutating func remove(_ id: LogEntry.ID) throws -> Removed {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { throw Problem.unknownEntry }
        let entry = entries.remove(at: index)
        guard case .timer(let event) = entry.content else { return Removed(entry: entry, forgot: nil) }
        let isNew = (forgottenTimers ?? []).union([event.timer]) != forgottenTimers
        forgottenTimers = (forgottenTimers ?? []).union([event.timer])
        return Removed(entry: entry, forgot: isNew ? event.timer : nil)
    }

    /// Undoes `remove`. It works on an ended session too, since the entry was there before.
    mutating func putBack(_ removed: Removed) {
        guard self[removed.entry.id] == nil else { return }
        insert(removed.entry)
        if let timer = removed.forgot { forgottenTimers?.remove(timer) }
    }

    /// Blank takes the title away.
    mutating func rename(_ title: String) { self.title = title.nilIfBlank }

    mutating func file(in topic: UUID?, isChosen: Bool) {
        self.topic = topic
        topicChosen = isChosen ? true : nil
    }

    /// Files one note apart from the rest, or back with them.
    mutating func file(_ note: LogEntry.ID, _ home: NoteHome) {
        guard let index = entries.firstIndex(where: { $0.id == note && $0.isNote }) else { return }
        entries[index].file(home)
    }

    mutating func end(at date: Date) throws {
        guard !isEnded else { throw Problem.ended }
        endedAt = max(date, startedAt)
    }

    /// "Yes, still at the bench."
    mutating func confirmOpen(at date: Date) throws {
        guard !isEnded else { throw Problem.ended }
        confirmedAt = date
    }

    private static func check(_ content: LogEntry.Content) throws {
        if case .note(let note) = content, note.text.isBlank { throw Problem.emptyNote }
        guard content.values.allSatisfy(\.value.isFinite) else { throw Problem.badValue }
    }
}
