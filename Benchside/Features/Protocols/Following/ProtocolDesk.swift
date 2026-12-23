import Foundation
import Observation

/// What the desk needs from the timers. `TimerBoard` is the real one.
@MainActor protocol TimerStarting: AnyObject {
    func start(name: String?, program: TimerProgram) throws -> TimerRun.ID
}

/// Follows protocols: each move is saved at once, and settled steps go into the running session's
/// record. Buttons call this, and voice can call the same functions.
@MainActor @Observable final class ProtocolDesk {
    private let runs: ItemKeeper<FollowedRun>
    private let library: ItemKeeper<SavedProtocol>
    private let timers: any TimerStarting
    private let log: SessionLog
    private let now: () -> Date
    /// Whether a step's timer starts when the step opens.
    private let startsTimers: () -> Bool
    /// By protocol: what was got out before its next run. Kept only until the app closes.
    var prepared: [UUID: Prepared] = [:]

    init(
        runs: (any ItemStoring<FollowedRun>)?, library: ItemKeeper<SavedProtocol>, timers: any TimerStarting,
        log: SessionLog, now: @escaping () -> Date = { .now },
        startsTimers: @escaping () -> Bool = { StepTimers.startWithStep }
    ) {
        self.runs = ItemKeeper(store: runs)
        self.library = library
        self.timers = timers
        self.log = log
        self.now = now
        self.startsTimers = startsTimers
    }

    // MARK: Looking

    subscript(id: UUID) -> FollowedRun? { runs[id] }

    /// Finished ones too, for looking back.
    var everyRun: [FollowedRun] { runs.items }

    /// Newest first.
    var underWay: [FollowedRun] {
        runs.items.filter { !$0.run.isEnded }.sorted { $0.run.startedAt > $1.run.startedAt }
    }

    func underWay(of protocolID: UUID) -> FollowedRun? { underWay.first { $0.run.protocolID == protocolID } }

    var isNotSaved: Bool { runs.notice == .notSaved }
    var unreadable: Int { if case .unreadable(let count) = runs.notice { count } else { 0 } }

    // MARK: Following

    /// Returns the run already under way if there is one, so a second tap cannot lose the place.
    func start(_ item: SavedProtocol) throws -> UUID {
        if let open = underWay(of: item.id) { return open.id }
        let followed = FollowedRun(run: try ProtocolRun(of: item.bench, at: now())).with(prepared.removeValue(forKey: item.id))
        runs.put(followed)
        opened(followed.id)
        return followed.id
    }

    // MARK: Same as last time

    /// What starting again would copy, to look over before it is started.
    struct Again: Hashable {
        /// The steps as they were in the end, with any changes made on the way.
        let content: ProtocolContent
        let last: LastTime
        /// Nil if the protocol was deleted.
        let saved: SavedProtocol?
        /// How the saved protocol differs from last time.
        let differences: [ProtocolDifference]
        let underWay: UUID?
    }

    func again(_ id: UUID) -> Again? {
        guard let item = runs[id] else { return nil }
        let content = item.run.editedContent
        let saved = library[item.run.protocolID]
        return Again(
            content: content, last: LastTime(of: item, in: sessions), saved: saved,
            differences: saved?.content.differences(from: content) ?? [], underWay: underWay(of: item.run.protocolID)?.id)
    }

    /// The last finished run of a protocol.
    func lastRun(of protocolID: UUID) -> FollowedRun? {
        runs.items.filter { $0.run.isEnded && $0.run.protocolID == protocolID }.max { $0.run.startedAt < $1.run.startedAt }
    }

    /// Newest first.
    func finished(of protocolID: UUID) -> [FollowedRun] {
        runs.items.filter { $0.run.isEnded && $0.run.protocolID == protocolID }.sorted { $0.run.startedAt > $1.run.startedAt }
    }

    /// The steps already in the Notebook stay there.
    func remove(_ id: UUID) { runs.remove(id) }
    func restore(_ item: FollowedRun) { runs.put(item) }

    /// The finished runs that a session has steps of.
    func finished(in session: Session) -> [FollowedRun] { session.runs.compactMap { runs[$0] }.filter(\.run.isEnded) }

    /// Starts again with the steps from last time, or with the protocol as it is saved now. Returns
    /// the run already under way if there is one.
    func startAgain(_ id: UUID, asSavedNow: Bool = false) throws -> UUID? {
        guard let item = runs[id], let again = again(id) else { return nil }
        if let open = again.underWay { return open }
        let run = if let saved = again.saved, asSavedNow || again.differences.isEmpty {
            try ProtocolRun(of: saved.bench, at: now())
        } else {
            try ProtocolRun(repeating: item.run, at: now())
        }
        runs.put(FollowedRun(run: run, last: again.last).with(prepared.removeValue(forKey: run.protocolID)))
        opened(run.id)
        return run.id
    }

    private var sessions: [Session] { log.past + [log.current].compactMap(\.self) }

    // MARK: Moving through the steps

    func next(_ id: UUID) throws {
        try change(id) { try $0.run.next(at: $1) }
        opened(id)
    }
    func back(_ id: UUID) throws { try change(id) { item, _ in try item.run.back() } }
    func skip(_ id: UUID, reason: String? = nil) throws {
        try change(id) { try $0.run.skip(reason: reason, at: $1) }
        opened(id)
    }
    func redo(_ id: UUID, reason: String? = nil) throws {
        try change(id) { try $0.run.redo(reason: reason, at: $1) }
        opened(id)
    }
    func reopenLast(_ id: UUID) throws { try change(id) { try $0.run.reopenLast(at: $1) } }
    func finish(_ id: UUID) throws { try change(id) { try $0.run.end(at: $1) } }

    /// Kept with the run, and in the Notebook: in the running session, or with the loose notes.
    func note(_ id: UUID, _ text: String) throws {
        try change(id) { try $0.run.note(text, at: $1) }
        log.addNote(text)
    }

    /// How it went, kept with the run like any other note.
    func noteOnRun(_ id: UUID, _ text: String) throws {
        try change(id) { try $0.run.noteOnRun(text, at: $1) }
        log.addNote(text)
    }

    /// Ticks something off for this run, or takes the tick away. `ready` is a `ReadyAhead.id` or a
    /// material's ID.
    func gotReady(_ id: UUID, _ ready: String, _ isReady: Bool = true) {
        try? change(id) { item, _ in
            var all = item.gotReady ?? []
            if isReady { all.insert(ready) } else { all.remove(ready) }
            item.gotReady = all
        }
    }

    /// The bottle taken for a material of this run. Nil takes it off the record again.
    func use(_ bottle: UsedBottle?, for material: Material.ID, in id: UUID) {
        try? change(id) { item, _ in
            var all = item.bottles ?? []
            all.set(bottle, for: material)
            item.bottles = all.isEmpty ? nil : all
        }
    }

    /// Starts the timer of the step on screen, or `program`, a time from the step's words. Does nothing
    /// if there is neither. The step itself stays as it was saved.
    func startTimer(_ id: UUID, _ program: TimerProgram? = nil) throws {
        guard let step = runs[id]?.run.current, !step.isSettled, let program = program ?? step.step.timer else { return }
        let timer = try timers.start(name: step.step.name, program: program)
        try change(id) { item, _ in
            if let earlier = item.timers[step.id] { item.earlierTimers = (item.earlierTimers ?? []).union([earlier]) }
            item.timers[step.id] = timer
        }
    }

    /// Keeps an answer with the step it was worked out for. A new answer to the same thing takes its place.
    func keep(_ answer: LoggedCalculation, on step: RunStep.ID, in id: UUID) {
        try? change(id) { item, _ in
            var answers = item.workedOut?[step] ?? []
            answers.removeAll { $0.record.kind == answer.record.kind }
            item.workedOut = (item.workedOut ?? [:]).merging([step: answers + [answer]]) { $1 }
        }
    }

    /// After a move to another step. Going back, or coming back to the app, never starts anything, and
    /// neither does a step that had a timer already. A timer that fails to start must not undo the move.
    private func opened(_ id: UUID) {
        guard startsTimers(), let item = runs[id], let step = item.run.current, item.timers[step.id] == nil else { return }
        try? startTimer(id)
    }

    // MARK: Changing the steps to come

    func changeStep(_ id: UUID, _ step: RunStep.ID, to new: ProtocolStep) throws {
        try change(id) { try $0.run.change(step, at: $1) { $0 = new } }
    }

    func add(_ id: UUID, _ step: ProtocolStep, before: RunStep.ID?) throws {
        try change(id) { try $0.run.add(step, before: before, at: $1) }
    }

    func move(_ id: UUID, _ step: RunStep.ID, before: RunStep.ID?) throws {
        try change(id) { try $0.run.move(step, before: before, at: $1) }
    }

    // MARK: Keeping the changes

    /// True if this run changed its steps, and no saved protocol has them that way yet.
    func hasUnsavedEdits(_ id: UUID) -> Bool {
        guard let run = runs[id]?.run, run.hasEdits else { return false }
        let steps = run.editedContent.steps
        return !library.items.contains { $0.content.steps == steps }
    }

    /// False if the protocol was deleted, or edited after the run began. A copy still works.
    func canSaveEdits(_ id: UUID) -> Bool {
        guard let run = runs[id]?.run, let item = library[run.protocolID] else { return false }
        return item.bench.version == run.savedVersion ?? run.startedVersion
    }

    func saveEdits(_ id: UUID) throws {
        guard let run = runs[id]?.run, var item = library[run.protocolID] else { return }
        try change(id) { followed, _ in try followed.run.saveEdits(to: &item.bench) }
        library.put(item)
    }

    /// `name` turns a count into a name for the copy.
    func saveEditsAsCopy(_ id: UUID, name: (Int) -> String) throws {
        guard let run = runs[id]?.run else { return }
        library.put(SavedProtocol(bench: try run.copyWithEdits(named: library.items.freeName(name))))
    }

    /// Saves only if something is different. A change that is refused throws and saves nothing.
    private func change(_ id: UUID, _ body: (inout FollowedRun, Date) throws -> Void) throws {
        guard let old = runs[id] else { return }
        var new = old
        try body(&new, now())
        guard new != old else { return }
        runs.put(new)
        let settled = Set(old.run.steps.filter(\.isSettled).map(\.id))
        for step in new.run.steps where step.isSettled && !settled.contains(step.id) {
            log.add(.step(StepEvent(run: id, protocolName: new.name, step: step, protocolID: new.run.protocolID, bottles: new.bottles)))
        }
    }
}
