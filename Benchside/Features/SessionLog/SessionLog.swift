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
    /// The last thing deleted, for as long as Undo is offered. It is already gone from the file, so
    /// closing the app makes it final.
    private(set) var removed: Removed?
    /// Called once a session is over. The topics use it to file the session.
    @ObservationIgnored var whenEnded: (Session) -> Void = { _ in }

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

    /// The running one too. Newest first.
    var all: [Session] { sessions.items.sorted { $0.startedAt > $1.startedAt } }

    /// Every note, in a session or not, newest first. Calculations kept outside a session are here too.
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
    @discardableResult func addNote(_ text: String, tags: Set<Note.Tag> = [], home: NoteHome = .asSession) -> Bool {
        writeNote(text, tags: tags, home: home) != nil
    }

    /// Puts a note in a session, running or ended, and says which entry it became. Without a session
    /// it goes in the running one, or on its own. Nil only if it is blank.
    @discardableResult func writeNote(
        _ text: String, tags: Set<Note.Tag> = [], in session: Session.ID? = nil, home: NoteHome = .asSession
    ) -> LogEntry.ID? {
        guard let text = text.nilIfBlank else { return nil }
        var entry = LogEntry(.note(Note(text, tags: tags)), at: now())
        entry.file(home)
        if var home = session.flatMap({ sessions[$0] }) ?? current, (try? home.add(entry)) != nil {
            sessions.put(home)
        } else {
            looseNotes.put(entry)
        }
        return entry.id
    }

    /// A calculation somebody asked to keep. Outside a session it goes with the loose notes.
    @discardableResult func keep(_ calculation: LoggedCalculation) -> Bool { keepEntry(calculation) != nil }

    /// The same, and says which entry it became.
    func keepEntry(_ calculation: LoggedCalculation) -> LogEntry.ID? {
        let content = LogEntry.Content.calculation(calculation)
        let entry = LogEntry(content, at: now())
        if change({ session, _ in try session.add(entry) }) { return entry.id }
        // A number that cannot be written down would stop every later note from being saved too.
        guard content.values.allSatisfy(\.value.isFinite) else { return nil }
        looseNotes.put(entry)
        return entry.id
    }

    /// Takes back an entry that was only just written. The screen that wrote it has its own Undo.
    func takeBack(_ id: LogEntry.ID) { if remove(id) { removed = nil } }

    // MARK: Changing and deleting

    struct Removed: Identifiable, Equatable {
        enum What: Equatable {
            case note(LogEntry)
            case entry(Session.Removed, from: Session.ID)
            case session(Session)
        }

        let id = UUID()
        let what: What
    }

    /// Changes a note, in a session or not, and keeps what it said before. False if it is blank.
    @discardableResult func editNote(_ id: LogEntry.ID, text: String, tags: Set<Note.Tag>) -> Bool {
        guard let text = text.nilIfBlank else { return false }
        let content = LogEntry.Content.note(Note(text, tags: tags))
        if var note = looseNotes[id] {
            note.correct(to: content, at: now())
            looseNotes.put(note)
            return true
        }
        guard var session = session(with: id), session[id]?.isNote == true,
            (try? session.correct(id, to: content, at: now())) != nil else { return false }
        sessions.put(session)
        return true
    }

    /// Deletes one entry or note, wherever it is.
    @discardableResult func remove(_ id: LogEntry.ID) -> Bool {
        if let note = looseNotes[id] {
            looseNotes.remove(id)
            removed = Removed(what: .note(note))
            return true
        }
        guard var session = session(with: id), let entry = try? session.remove(id) else { return false }
        sessions.put(session)
        removed = Removed(what: .entry(entry, from: session.id))
        return true
    }

    /// Deletes a session with all its entries. Ask first. Timers keep running.
    @discardableResult func removeSession(_ id: Session.ID) -> Bool {
        guard let session = sessions[id] else { return false }
        sessions.remove(id)
        removed = Removed(what: .session(session))
        return true
    }

    /// Puts back the last thing deleted.
    func undoRemove() {
        switch removed?.what {
        case .note(let note): looseNotes.put(note)
        case .session(let session): sessions.put(session)
        case .entry(let entry, let id):
            // Read again, because more may have been written down since.
            if var session = sessions[id] {
                session.putBack(entry)
                sessions.put(session)
            }
        case nil: break
        }
        removed = nil
    }

    /// The time for Undo is over. Does nothing if something else was deleted since.
    func forgetRemoved(_ id: Removed.ID) { if removed?.id == id { removed = nil } }

    func renameSession(_ id: Session.ID, to title: String) {
        guard var session = sessions[id] else { return }
        session.rename(title)
        sessions.put(session)
    }

    /// Use `TopicBook`, which knows the topics.
    func file(_ id: Session.ID, in topic: UUID?, isChosen: Bool) {
        guard var session = sessions[id] else { return }
        let old = session
        session.file(in: topic, isChosen: isChosen)
        if session != old { sessions.put(session) }
    }

    /// Use `TopicBook` here too.
    func file(note id: LogEntry.ID, _ home: NoteHome) {
        if var note = looseNotes[id] {
            guard note.home != home else { return }
            note.file(home)
            looseNotes.put(note)
        } else if var session = session(with: id), session[id]?.home != home {
            session.file(id, home)
            sessions.put(session)
        }
    }

    /// Nil for a note written outside a session.
    func session(with entry: LogEntry.ID) -> Session? { sessions.items.first { $0[entry] != nil } }

    /// An entry or a note, wherever it is.
    func entry(_ id: LogEntry.ID) -> LogEntry? { looseNotes[id] ?? session(with: id)?[id] }

    // MARK: Starting and ending

    /// Does nothing if a session is already running.
    func start() {
        guard !isInSession else { return }
        // Putting back a session that was still running would make two at once.
        if case .session = removed?.what { removed = nil }
        sessions.put(Session(startedAt: now()))
    }

    /// Ends the session, now or at an earlier moment for one that was forgotten.
    @discardableResult func end(at date: Date? = nil) -> Session? {
        guard let id = current?.id, change({ try $0.end(at: date ?? $1) }) else { return nil }
        sessions[id].map(whenEnded)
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
