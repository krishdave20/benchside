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

    init(
        runs: (any ItemStoring<FollowedRun>)?, library: ItemKeeper<SavedProtocol>, timers: any TimerStarting,
        log: SessionLog, now: @escaping () -> Date = { .now }
    ) {
        self.runs = ItemKeeper(store: runs)
        self.library = library
        self.timers = timers
        self.log = log
        self.now = now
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
        let followed = FollowedRun(run: try ProtocolRun(of: item.bench, at: now()))
        runs.put(followed)
        return followed.id
    }

    func next(_ id: UUID) throws { try change(id) { try $0.run.next(at: $1) } }
    func back(_ id: UUID) throws { try change(id) { item, _ in try item.run.back() } }
    func skip(_ id: UUID, reason: String? = nil) throws { try change(id) { try $0.run.skip(reason: reason, at: $1) } }
    func redo(_ id: UUID, reason: String? = nil) throws { try change(id) { try $0.run.redo(reason: reason, at: $1) } }
    func reopenLast(_ id: UUID) throws { try change(id) { try $0.run.reopenLast(at: $1) } }
    func finish(_ id: UUID) throws { try change(id) { try $0.run.end(at: $1) } }

    /// Kept with the run, and in the running session if there is one.
    func note(_ id: UUID, _ text: String) throws {
        try change(id) { try $0.run.note(text, at: $1) }
        log.add(.note(Note(text.trimmed)))
    }

    /// Starts the timer of the step on screen. Does nothing if that step has none.
    func startTimer(_ id: UUID) throws {
        guard let step = runs[id]?.run.current, !step.isSettled, let program = step.step.timer else { return }
        let timer = try timers.start(name: step.step.name, program: program)
        try change(id) { item, _ in item.timers[step.id] = timer }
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
            log.add(.step(StepEvent(run: id, protocolName: new.name, step: step)))
        }
    }
}
