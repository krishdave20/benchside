import Foundation
import Observation

/// Questions for the PI, meetings, to-dos and drafts. Nothing in here is ever sent to anyone.
///
/// The notes stay in `SessionLog`. This adds what a note cannot say itself, such as an answer.
@MainActor @Observable final class MyWeek {
    let log: SessionLog
    private let marks: ItemKeeper<NoteMark>
    /// Used by `MyWeek+Meetings.swift`.
    let meetingKeeper: ItemKeeper<LabMeeting>
    private let drafts: ItemKeeper<MethodsDraft>
    @ObservationIgnored let now: () -> Date
    @ObservationIgnored private let defaults: UserDefaults
    private static let mentorKey = "week.mentor"
    private static let putAwayKey = "week.catchUp.putAway"

    /// Pass nil for a file that could not be opened. It still works, and says it can't save.
    init(
        log: SessionLog, marks: (any ItemStoring<NoteMark>)?, meetings: (any ItemStoring<LabMeeting>)?,
        drafts: (any ItemStoring<MethodsDraft>)?, defaults: UserDefaults = .standard, now: @escaping () -> Date = { .now }
    ) {
        self.log = log
        self.marks = ItemKeeper(store: marks)
        meetingKeeper = ItemKeeper(store: meetings)
        self.drafts = ItemKeeper(store: drafts)
        self.defaults = defaults
        self.now = now
        mentor = Mentor(saved: defaults.string(forKey: Self.mentorKey))
        catchUpPutAway = defaults.object(forKey: Self.putAwayKey) as? Date
        dropLeftovers()
    }

    /// PI, advisor, mentor or a name.
    var mentor: Mentor {
        didSet { defaults.set(mentor.saved, forKey: Self.mentorKey) }
    }

    /// The last thing in the record when somebody closed the catch-up. Something newer brings it back
    /// after the next break.
    private(set) var catchUpPutAway: Date? {
        didSet { defaults.set(catchUpPutAway, forKey: Self.putAwayKey) }
    }

    func putAway(_ catchUp: CatchUp) { catchUpPutAway = catchUp.lastActivity }

    /// Nil unless someone has been away for a few days and has not closed it.
    func catchUp(runs: [FollowedRun], timers: TimerSet) -> CatchUp? {
        CatchUp(
            sessions: sessions, notes: log.notes, toDos: openToDos.count, questions: openQuestions.count, runs: runs,
            timers: timers, putAway: catchUpPutAway, now: now())
    }

    /// The running one too.
    var sessions: [Session] { log.past + [log.current].compactMap(\.self) }

    var isNotSaved: Bool {
        log.isNotSaved || marks.notice == .notSaved || meetingKeeper.notice == .notSaved
            || drafts.notice == .notSaved
    }

    // MARK: Questions

    /// Oldest first, because those have waited longest.
    var openQuestions: [PIQuestion] { questions.filter { !$0.mark.isDone } }

    /// The one ticked off last comes first.
    var answeredQuestions: [PIQuestion] {
        questions.filter(\.mark.isDone).sorted { ($0.mark.doneAt ?? .distantPast) > ($1.mark.doneAt ?? .distantPast) }
    }

    func question(_ id: LogEntry.ID) -> PIQuestion? {
        guard let entry = log.entry(id), entry.note?.tags.contains(.question) == true else { return nil }
        return PIQuestion(entry: entry, mark: mark(id), session: log.session(with: id))
    }

    /// Notes that could become a question with one tap, newest first.
    var plainNotes: [LogEntry] { log.notes.filter { $0.note?.tags.isDisjoint(with: [.question, .toDo, .dump]) == true } }

    /// The one function for voice and touch alike. It saves the exact words in the session they are
    /// about, which is the running one unless another is named. Without a session it is a note on
    /// its own. Nil only if the words are blank.
    @discardableResult func addQuestion(_ words: String, during session: Session.ID? = nil) -> LogEntry.ID? {
        log.writeNote(words, tags: [.question], in: session)
    }

    /// Turns a note into a question, or back into a plain note.
    func setQuestion(_ id: LogEntry.ID, _ isQuestion: Bool) {
        guard let note = log.entry(id)?.note else { return }
        log.editNote(id, text: note.text, tags: isQuestion ? note.tags.union([.question]) : note.tags.subtracting([.question]))
    }

    // MARK: To-dos

    /// Oldest first.
    var openToDos: [LogEntry] { toDos.filter { !mark($0.id).isDone } }

    /// The one done last comes first.
    var doneToDos: [LogEntry] {
        toDos.filter { mark($0.id).isDone }
            .sorted { (mark($0.id).doneAt ?? .distantPast) > (mark($1.id).doneAt ?? .distantPast) }
    }

    /// `origin` is what it was made from, if anything. Nil only if the words are blank.
    @discardableResult func addToDo(_ words: String, from origin: NoteMark.Origin? = nil) -> LogEntry.ID? {
        let id = log.writeNote(words, tags: [.toDo])
        if let id, let origin { setOrigin(id, origin) }
        return id
    }

    func setOrigin(_ id: LogEntry.ID, _ origin: NoteMark.Origin) { change(id) { $0.origin = origin } }

    /// The to-dos made from a question or a meeting.
    func toDos(from id: UUID) -> [LogEntry] { toDos.filter { mark($0.id).origin?.id == id } }

    private var toDos: [LogEntry] { log.notes.reversed().filter { $0.note?.tags.contains(.toDo) == true } }

    // MARK: Ticking off

    func mark(_ id: LogEntry.ID) -> NoteMark { marks[id] ?? NoteMark(id: id) }

    func setDone(_ id: LogEntry.ID, _ isDone: Bool) {
        change(id) { $0.doneAt = isDone ? $0.doneAt ?? now() : nil }
    }

    /// Blank takes the answer away. Writing one also ticks the question off.
    func answer(_ id: LogEntry.ID, _ words: String) {
        change(id) { mark in
            mark.answer = words.nilIfBlank
            if mark.answer != nil { mark.doneAt = mark.doneAt ?? now() }
        }
    }

    /// Puts a mark back as it was, for Undo.
    func restore(_ mark: NoteMark) { change(mark.id) { $0 = mark } }

    private func change(_ id: LogEntry.ID, _ body: (inout NoteMark) -> Void) {
        let old = mark(id)
        var new = old
        body(&new)
        guard new != old else { return }
        if new.isEmpty { marks.remove(id) } else { marks.put(new) }
    }

    // MARK: Methods drafts

    /// The words somebody changed. Nil if the draft is still as the record wrote it.
    func draft(of session: Session.ID) -> String? { drafts[session]?.text }

    func saveDraft(_ text: String?, of session: Session.ID) {
        guard text != drafts[session]?.text else { return }
        if let text { drafts.put(MethodsDraft(id: session, text: text)) } else { drafts.remove(session) }
    }

    // MARK: Cleaning up

    /// For someone who deletes their notes along with their account. False if a file refused.
    func eraseEverything() -> Bool {
        for mark in marks.items { marks.remove(mark.id) }
        for meeting in meetingKeeper.items { meetingKeeper.remove(meeting.id) }
        for draft in drafts.items { drafts.remove(draft.id) }
        mentor = .pi
        catchUpPutAway = nil
        return marks.notice != .notSaved && meetingKeeper.notice != .notSaved && drafts.notice != .notSaved
    }

    /// An answer goes for good at the next launch after its question was deleted, and a methods draft
    /// after its session was. Until then Undo can
    /// still bring both back. Does nothing if any page could not be read, since its answer is not a leftover.
    private func dropLeftovers() {
        guard !log.isNotSaved, log.unreadable == 0 else { return }
        for mark in marks.items where log.entry(mark.id) == nil { marks.remove(mark.id) }
        for draft in drafts.items where log[draft.id] == nil { drafts.remove(draft.id) }
    }

    private var questions: [PIQuestion] {
        log.notes.reversed().filter { $0.note?.tags.contains(.question) == true }
            .map { PIQuestion(entry: $0, mark: mark($0.id), session: log.session(with: $0.id)) }
    }
}
