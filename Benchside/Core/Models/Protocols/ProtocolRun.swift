import Foundation

/// One time through a protocol.
///
/// The run copies the protocol when it starts, so later edits to the protocol do not reach
/// it. Settled steps (done, skipped or stopped) always come before the steps still to do.
/// That order is also the order things happened in, and nothing before the line is edited.
///
/// There is no clock in here. Each change takes the date it happened. A change that is
/// refused throws, and leaves the run as it was.
struct ProtocolRun: Identifiable, Hashable, Codable, Sendable {
    enum Problem: Error, Hashable {
        case noSteps, noStepsLeft, atFirstStep, alreadySettled, nothingToReopen
        case unknownStep, differentStep, emptyNote, ended
        case badStep(ProtocolStep.Problem)
        case differentProtocol
        /// The saved protocol was edited after this run began. Offer to save a copy.
        case protocolChanged(version: Int)
    }

    let id: UUID
    let protocolID: UUID
    let startedVersion: Int
    /// The protocol as it was when the run began.
    let original: ProtocolContent
    let startedAt: Date

    // `private(set)` means other files can read these but only this file can change them.
    private(set) var endedAt: Date?
    private(set) var steps: [RunStep]
    private(set) var changes: [RunChange] = []
    /// The step on screen. One past the last step once every step is settled.
    private(set) var position = 0
    /// The version this run's edits were last saved as.
    private(set) var savedVersion: Int?

    init(id: UUID = UUID(), of saved: BenchProtocol, at date: Date) throws {
        guard !saved.content.steps.isEmpty else { throw Problem.noSteps }
        self.id = id
        protocolID = saved.id
        startedVersion = saved.version
        original = saved.content
        startedAt = date
        steps = saved.content.steps.map { RunStep(id: UUID(), step: $0, planned: $0) }
    }

    /// The steps as an earlier run had them in the end, which may not be how the protocol is saved.
    /// No saved version matches 0, so changes made in this run can only be saved as a copy.
    init(id: UUID = UUID(), repeating earlier: ProtocolRun, at date: Date) throws {
        let content = earlier.editedContent
        guard !content.steps.isEmpty else { throw Problem.noSteps }
        self.id = id
        protocolID = earlier.protocolID
        startedVersion = 0
        original = content
        startedAt = date
        steps = content.steps.map { RunStep(id: UUID(), step: $0, planned: $0) }
    }

    // MARK: Questions

    /// Nil once every step is settled.
    var current: RunStep? { steps.indices.contains(position) ? steps[position] : nil }
    var upNext: RunStep? { steps.indices.contains(position + 1) ? steps[position + 1] : nil }
    /// True if the step on screen is already settled, as it is after going back.
    var isLookingBack: Bool { position < firstPending }
    var stepsLeft: Int { steps.count - firstPending }
    var isEnded: Bool { endedAt != nil }

    private var firstPending: Int { steps.firstIndex { !$0.isSettled } ?? steps.count }

    // MARK: Following

    /// Marks the current step done and moves on. After going back, only moves on.
    mutating func next(at date: Date) throws {
        try checkCurrent()
        if !steps[position].isSettled { steps[position].outcome = .done(at: date) }
        position += 1
    }

    /// Marks the current step done and stays on it.
    mutating func markDone(at date: Date) throws {
        try checkCurrentIsPending()
        steps[position].outcome = .done(at: date)
    }

    mutating func skip(reason: String? = nil, at date: Date) throws {
        try checkCurrentIsPending()
        steps[position].outcome = .skipped(reason: reason?.nilIfBlank, at: date)
        position += 1
    }

    /// Shows the step before. What was recorded for it stays.
    mutating func back() throws {
        try checkOpen()
        guard position > 0 else { throw Problem.atFirstStep }
        position -= 1
    }

    /// Does the step on screen again, as a new attempt that comes next. If the step was under
    /// way, that attempt is recorded as stopped.
    mutating func redo(reason: String? = nil, at date: Date) throws {
        try checkCurrent()
        let old = steps[position]
        // An earlier attempt may be on screen. The latest one has the latest edits.
        let latest = steps.last { $0.step.id == old.step.id } ?? old
        let attempt = RunStep(id: UUID(), step: latest.step, planned: old.planned, isRepeat: true)
        if !old.isSettled { steps[position].outcome = .stopped(reason: reason?.nilIfBlank, at: date) }
        position = firstPending
        steps.insert(attempt, at: position)
        record(.repeated(step: old.id, as: attempt.id, reason: reason?.nilIfBlank), at: date)
    }

    /// For a step marked done or skipped by mistake, such as a misheard "next". Only the last
    /// settled step can be reopened, and what it had been marked stays on the record.
    mutating func reopenLast(at date: Date) throws {
        try checkOpen()
        let index = firstPending - 1
        guard index >= 0 else { throw Problem.nothingToReopen }
        let was = steps[index].outcome
        // A stopped attempt already has a new one after it.
        if case .stopped = was { throw Problem.nothingToReopen }
        steps[index].outcome = .pending
        position = index
        record(.reopened(step: steps[index].id, was: was), at: date)
    }

    mutating func note(_ text: String, at date: Date) throws {
        try checkOpen()
        guard let text = text.nilIfBlank else { throw Problem.emptyNote }
        record(.noted(step: current?.id, text), at: date)
    }

    /// How it went, for the whole run and not for a step. This works after the end too, since that is
    /// when it is asked.
    mutating func noteOnRun(_ text: String, at date: Date) throws {
        guard let text = text.nilIfBlank else { throw Problem.emptyNote }
        record(.noted(step: nil, text), at: date)
    }

    /// Closes the run. Steps not reached stay pending, so the record shows them as not done.
    mutating func end(at date: Date) throws {
        try checkOpen()
        endedAt = date
    }

    // MARK: Editing the steps still to do

    /// Changes one step for this run. Pass `RunStep.id`.
    mutating func change(
        _ id: RunStep.ID, reason: String? = nil, at date: Date, _ edit: (inout ProtocolStep) throws -> Void
    ) throws {
        let index = try pendingIndex(of: id)
        let old = steps[index].step
        var new = old
        try edit(&new)
        guard new.id == old.id else { throw Problem.differentStep }
        guard new != old else { return }
        if let problem = new.problem { throw Problem.badStep(problem) }
        steps[index].step = new
        record(.changed(step: id, from: old, to: new, reason: reason?.nilIfBlank), at: date)
    }

    /// Adds a step before another one, or at the end if `before` is nil.
    mutating func add(_ step: ProtocolStep, before: RunStep.ID?, at date: Date) throws {
        try checkOpen()
        let index = try before.map { try pendingIndex(of: $0) } ?? steps.count
        guard !steps.contains(where: { $0.step.id == step.id }) else { throw Problem.differentStep }
        if let problem = step.problem { throw Problem.badStep(problem) }
        let added = RunStep(id: UUID(), step: step, planned: nil)
        steps.insert(added, at: index)
        record(.added(step: added.id), at: date)
    }

    /// Moves a step before another one, or to the end if `before` is nil.
    mutating func move(_ id: RunStep.ID, before: RunStep.ID?, at date: Date) throws {
        let from = try pendingIndex(of: id)
        var to = try before.map { try pendingIndex(of: $0) } ?? steps.count
        // Taking the step out shifts everything after it down by one.
        if to > from { to -= 1 }
        guard to != from else { return }
        steps.insert(steps.remove(at: from), at: to)
        record(.moved(step: id, from: from, to: to), at: date)
    }

    // MARK: Keeping the edits

    /// Saves this run's edits as a new version of its protocol. Nothing calls this for the
    /// user: it is their choice. Refuses if the protocol was edited elsewhere in the meantime,
    /// since saving would undo that edit.
    mutating func saveEdits(to saved: inout BenchProtocol) throws {
        guard saved.id == protocolID else { throw Problem.differentProtocol }
        guard saved.version == savedVersion ?? startedVersion else {
            throw Problem.protocolChanged(version: saved.version)
        }
        let edited = editedContent
        try saved.edit { $0 = edited }
        savedVersion = saved.version
    }

    // MARK: Checks

    private mutating func record(_ kind: RunChange.Kind, at date: Date) {
        changes.append(RunChange(kind: kind, at: date))
    }

    private func checkOpen() throws {
        guard !isEnded else { throw Problem.ended }
    }

    private func checkCurrent() throws {
        try checkOpen()
        guard current != nil else { throw Problem.noStepsLeft }
    }

    private func checkCurrentIsPending() throws {
        try checkCurrent()
        guard !steps[position].isSettled else { throw Problem.alreadySettled }
    }

    private func pendingIndex(of id: RunStep.ID) throws -> Int {
        try checkOpen()
        guard let index = steps.firstIndex(where: { $0.id == id }) else { throw Problem.unknownStep }
        guard !steps[index].isSettled else { throw Problem.alreadySettled }
        return index
    }
}
