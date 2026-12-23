import Foundation

/// A run as it is saved: the run itself, and the timers started for its steps.
struct FollowedRun: Identifiable, Hashable, Codable, Sendable {
    var run: ProtocolRun
    /// Named by `RunStep.id`, so a second attempt at a step has a timer of its own.
    var timers: [RunStep.ID: TimerRun.ID] = [:]
    /// Set if this repeats an earlier run. Optional, so runs saved before this still read.
    var last: LastTime?
    /// What was ticked off for this run only, by `ReadyAhead.id` or the ID of a material. Optional, so
    /// runs saved before this still read.
    var gotReady: Set<String>?
    /// Timers of a step that got another one since, such as the first of two waits. Optional, like the above.
    var earlierTimers: Set<TimerRun.ID>?
    /// What was worked out in a step, by `RunStep.id`. Optional, like the above.
    var workedOut: [RunStep.ID: [LoggedCalculation]]?
    /// The saved bottles that were taken for it. Optional, so runs saved before this still read.
    var bottles: [UsedBottle]?

    var id: UUID { run.id }
    var name: String { run.original.name }

    var allTimers: Set<TimerRun.ID> { Set(timers.values).union(earlierTimers ?? []) }

    func isReady(_ id: String) -> Bool { gotReady?.contains(id) ?? false }
}

extension ProtocolRun {
    /// How the steps went. A step done on any attempt counts as done.
    struct Tally: Hashable, Sendable {
        var done = 0
        var skipped = 0
        var notReached = 0
        var total: Int { done + skipped + notReached }
    }

    /// Without repeats, so doing a step again does not make the protocol longer.
    var stepCount: Int { steps.count(where: { !$0.isRepeat }) }

    /// Counts from 1. Every attempt at a step has the same number.
    func number(of step: RunStep) -> Int {
        (steps.filter { !$0.isRepeat }.firstIndex { $0.step.id == step.step.id } ?? 0) + 1
    }

    /// True if the step on screen is the last one settled, which is the only one `reopenLast` takes.
    var canReopen: Bool {
        guard !isEnded, let current, current.isSettled, position == steps.count - stepsLeft - 1 else { return false }
        if case .stopped = current.outcome { return false }
        return true
    }

    var tally: Tally {
        steps.filter { !$0.isRepeat }.reduce(into: Tally()) { tally, first in
            let outcomes = steps.filter { $0.step.id == first.step.id }.map(\.outcome)
            if outcomes.contains(where: { if case .done = $0 { true } else { false } }) {
                tally.done += 1
            } else if outcomes.contains(where: { if case .skipped = $0 { true } else { false } }) {
                tally.skipped += 1
            } else {
                tally.notReached += 1
            }
        }
    }

    /// Notes written while this attempt was on screen, oldest first.
    func notes(on step: RunStep.ID) -> [String] {
        changes.compactMap { change in
            if case .noted(let noted, let text) = change.kind, noted == step { text } else { nil }
        }
    }

    /// Notes about the whole run, oldest first.
    var notesOnRun: [String] {
        changes.compactMap { if case .noted(nil, let text) = $0.kind { text } else { nil } }
    }
    var hasNoteOnRun: Bool { !notesOnRun.isEmpty }

    var hasNotes: Bool { changes.contains { if case .noted = $0.kind { true } else { false } } }
}
