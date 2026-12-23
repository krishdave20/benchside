import Foundation
import Observation

/// The running session, the past ones, and notes written outside a session.
///
/// Each change is saved before the function returns, so a closed app or a flat battery loses
/// nothing. The running session is simply the one with no end, which is how it is found again.
@MainActor @Observable final class SessionLog {
    private let sessions: ItemKeeper<Session>
    private let looseNotes: ItemKeeper<LogEntry>
    private let now: () -> Date

    /// Pass nil for a file that could not be opened. The log still works, and says it can't save.
    init(
        sessions: (any ItemStoring<Session>)?, notes: (any ItemStoring<LogEntry>)?,
        now: @escaping () -> Date = { .now }
    ) {
        self.sessions = ItemKeeper(store: sessions)
        looseNotes = ItemKeeper(store: notes)
        self.now = now
    }

    // MARK: Looking

    /// Constant listening and the screen that stays awake follow this.
    var isInSession: Bool { current != nil }
    var current: Session? { sessions.items.last { !$0.isEnded } }
    /// Newest first.
    var past: [Session] { sessions.items.filter(\.isEnded).sorted { $0.startedAt > $1.startedAt } }

    /// Every note, in a session or not, newest first.
    var notes: [LogEntry] {
        (looseNotes.items + sessions.items.flatMap { $0.entries.filter(\.isNote) }).sorted { $0.at > $1.at }
    }

    subscript(id: Session.ID) -> Session? { sessions[id] }

    var isNotSaved: Bool { sessions.notice == .notSaved || looseNotes.notice == .notSaved }

    /// Sessions and notes that are in the files but could not be read.
    var unreadable: Int {
        func count<Item>(_ notice: ItemKeeper<Item>.Notice?) -> Int { if case .unreadable(let count) = notice { count } else { 0 } }
        return count(sessions.notice) + count(looseNotes.notice)
    }

    func looksForgotten(_ timers: TimerSet) -> Bool { current?.looksForgotten(timers, at: now()) ?? false }

    // MARK: Adding

    /// The one function other features call. It adds to the running session. Outside one it does
    /// nothing and returns false, so nobody has to check first.
    @discardableResult func add(_ content: LogEntry.Content) -> Bool {
        change { try $0.add(LogEntry(content, at: $1)) }
    }

    /// A note always has somewhere to go. False only if it is blank.
    @discardableResult func addNote(_ text: String, tags: Set<Note.Tag> = []) -> Bool {
        guard let text = text.nilIfBlank else { return false }
        let note = Note(text, tags: tags)
        if add(.note(note)) { return true }
        looseNotes.put(LogEntry(.note(note), at: now()))
        return true
    }

    // MARK: Starting and ending

    /// Does nothing if a session is already running.
    func start() {
        guard !isInSession else { return }
        sessions.put(Session(startedAt: now()))
    }

    /// Ends the session, now or at an earlier moment for one that was forgotten.
    @discardableResult func end(at date: Date? = nil) -> Session? {
        guard let id = current?.id, change({ try $0.end(at: date ?? $1) }) else { return nil }
        return sessions[id]
    }

    func confirmStillOpen() { change { try $0.confirmOpen(at: $1) } }

    /// Call when the timers change, and when the app comes back, since one may have run out.
    func follow(_ timers: TimerSet, from before: TimerSet? = nil) {
        change { try $0.follow(timers, from: before ?? timers, at: $1) }
    }

    /// Saves only if something is different.
    @discardableResult private func change(_ body: (inout Session, Date) throws -> Void) -> Bool {
        guard var session = current else { return false }
        let old = session
        guard (try? body(&session, now())) != nil else { return false }
        if session != old { sessions.put(session) }
        return true
    }
}
