import Foundation

/// What differs between two runs of one protocol, and which saved bottles they had in common.
///
/// It lists what was recorded. It never says which difference mattered, and never which run went
/// better.
struct RunComparison: Hashable, Sendable {
    /// How one step went, without the times.
    struct Fate: Hashable, Sendable {
        enum Outcome: Hashable, Sendable { case done, skipped(reason: String?), stopped(reason: String?), notReached }
        var outcome: Outcome
        /// More than 1 if the step was started again.
        var attempts: Int
    }

    struct StepDifference: Hashable, Sendable {
        let name: String
        let earlier: Fate
        let later: Fate
    }

    /// The same calculation or reading in both runs, or in one of them.
    struct ValueDifference: Hashable, Sendable {
        enum Subject: Hashable, Sendable {
            case calculation(CalculationKind, reagent: String?)
            case reading(String)
        }
        let subject: Subject
        /// Every time it was recorded, in order. Empty if it never was.
        var earlier: [LogEntry.Content] = []
        var later: [LogEntry.Content] = []
    }

    let steps: [ProtocolDifference]
    let outcomes: [StepDifference]
    /// Each side has only the notes the other one lacks.
    let earlierNotes: [String]
    let laterNotes: [String]
    let values: [ValueDifference]
    let sharedBottles: [LoggedCalculation.Bottle]
    /// Both ran in one session. Its numbers and bottles can't be told apart, so none are listed.
    let sharesSession: Bool

    var hasDifferences: Bool {
        !(steps.isEmpty && outcomes.isEmpty && earlierNotes.isEmpty && laterNotes.isEmpty && values.isEmpty)
    }

    /// Nil if they are not two runs of one protocol. The order they are given in does not matter.
    init?(_ one: ProtocolRun, _ other: ProtocolRun, sessions: [Session]) {
        guard one.protocolID == other.protocolID, one.id != other.id else { return nil }
        let (earlier, later) = one.startedAt <= other.startedAt ? (one, other) : (other, one)
        let (old, new) = (earlier.editedContent, later.editedContent)
        steps = new.differences(from: old)

        outcomes = new.steps.compactMap { step in
            // A step only one run had is already in the list of steps.
            guard let before = earlier.fate(of: step.id), let after = later.fate(of: step.id), before != after else { return nil }
            return StepDifference(name: step.name, earlier: before, later: after)
        }

        let (then, now) = (earlier.allNotes, later.allNotes)
        earlierNotes = then.filter { !now.contains($0) }
        laterNotes = now.filter { !then.contains($0) }

        // A run that was left and picked up again can be in more than one session.
        let before = sessions.filter { $0.runs.contains(earlier.id) }.sorted { $0.startedAt < $1.startedAt }
        let after = sessions.filter { $0.runs.contains(later.id) }.sorted { $0.startedAt < $1.startedAt }
        sharesSession = !Set(before.map(\.id)).isDisjoint(with: after.map(\.id))
        guard !sharesSession else {
            (values, sharedBottles) = ([], [])
            return
        }
        var found: [ValueDifference] = []
        func collect(_ sessions: [Session], _ side: WritableKeyPath<ValueDifference, [LogEntry.Content]>) {
            for content in sessions.flatMap(\.entries).map(\.content) {
                guard let subject = content.subject else { continue }
                let index = found.firstIndex { $0.subject == subject } ?? found.endIndex
                if index == found.endIndex { found.append(ValueDifference(subject: subject)) }
                found[index][keyPath: side].append(content)
            }
        }
        collect(before, \.earlier)
        collect(after, \.later)
        values = found.filter { $0.earlier.map(\.values) != $0.later.map(\.values) }
        let bottles = Set(after.flatMap(\.bottlesUsed).map(\.id))
        sharedBottles = before.flatMap(\.bottlesUsed).reduce(into: []) { shared, bottle in
            if bottles.contains(bottle.id), !shared.contains(where: { $0.id == bottle.id }) { shared.append(bottle) }
        }
    }
}

private extension LogEntry.Content {
    /// Names are matched without capitals. Two different names are never taken for the same thing.
    var subject: RunComparison.ValueDifference.Subject? {
        switch self {
        case .calculation(let made): .calculation(made.record.kind, reagent: made.reagent?.lowercased())
        case .reading(let value): .reading(value.label.lowercased())
        case .note, .timer, .step: nil
        }
    }
}

private extension ProtocolRun {
    var allNotes: [String] {
        changes.compactMap { if case .noted(_, let text) = $0.kind { text } else { nil } }
    }

    /// Nil if the run had no such step. Done on any attempt counts as done, as in `tally`.
    func fate(of step: UUID) -> RunComparison.Fate? {
        let attempts = steps.filter { $0.step.id == step }
        guard !attempts.isEmpty else { return nil }
        var outcome = RunComparison.Fate.Outcome.notReached
        for attempt in attempts where outcome != .done {
            switch attempt.outcome {
            case .pending: break
            case .done: outcome = .done
            case .skipped(let reason, _): outcome = .skipped(reason: reason)
            case .stopped(let reason, _): outcome = .stopped(reason: reason)
            }
        }
        return RunComparison.Fate(outcome: outcome, attempts: attempts.count)
    }
}
