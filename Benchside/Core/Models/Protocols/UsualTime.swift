import Foundation

/// How long a step took the same person before, from one tap to the next. Pauses are in it, so it is
/// something to suggest and never something to fill in.
enum UsualTime {
    /// Fewer runs than this say little.
    static let fewest = 3
    /// Older ones say less about how somebody works now.
    private static let latest = 5

    /// The shortest and longest of the last few runs, in whole minutes. Nil without enough of them.
    static func minutes(for step: ProtocolStep, in runs: [ProtocolRun]) -> ClosedRange<Int>? {
        let took = runs.filter(\.isEnded).sorted { $0.startedAt > $1.startedAt }.lazy
            .compactMap { seconds(for: step, in: $0) }.prefix(latest)
        guard took.count >= fewest, let shortest = took.min(), let longest = took.max() else { return nil }
        let from = max(1, Int(shortest / 60))
        return from...max(from, Int((longest / 60).rounded(.up)))
    }

    /// Nil if it was skipped, done twice, reopened, or worded differently then.
    private static func seconds(for step: ProtocolStep, in run: ProtocolRun) -> TimeInterval? {
        let attempts = run.steps.indices.filter { run.steps[$0].step.id == step.id }
        guard attempts.count == 1, let index = attempts.first, run.steps[index].step.name == step.name,
            case .done(let end) = run.steps[index].outcome
        else { return nil }
        let before = index > 0 ? run.steps[index - 1] : nil
        let reopened = run.changes.contains { change in
            if case .reopened(let id, _) = change.kind { id == run.steps[index].id || id == before?.id } else { false }
        }
        guard !reopened, let start = before.map(\.outcome.date) ?? run.startedAt, end > start else { return nil }
        return end.timeIntervalSince(start)
    }
}

extension RunStep.Outcome {
    /// Nil for a step still to do.
    var date: Date? {
        switch self {
        case .pending: nil
        case .done(let date), .skipped(_, let date), .stopped(_, let date): date
        }
    }
}
