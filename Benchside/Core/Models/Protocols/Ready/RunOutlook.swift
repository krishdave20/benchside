import Foundation

/// What is coming up in a run, as things stand at one moment. There is no clock in here.
struct RunOutlook {
    /// Something to get ready, and when to say so.
    struct Ready: Hashable, Identifiable {
        let ahead: ReadyAhead
        /// Counted from 1, as in the run.
        let number: Int
        /// When to say it. Nil if that is not known yet.
        let due: Date?
        /// When to start, which is only known if every step up to then has a time and the timer runs.
        let startBy: Date?
        /// When the step comes, if known.
        let needed: Date?
        var id: String { ahead.id }

        func isDue(at date: Date) -> Bool { due.map { $0 <= date } ?? false }
    }

    let item: FollowedRun
    /// The timer of the first step still to do, if it was started.
    let timer: TimerRun?
    let date: Date
    let leads: ReadyLeads

    init(_ item: FollowedRun, timers: (TimerRun.ID) -> TimerRun?, at date: Date, leads: ReadyLeads) {
        self.item = item
        timer = item.run.firstToDo.flatMap { item.timers[$0.id] }.flatMap(timers)
        self.date = date
        self.leads = leads
    }

    /// For the steps after the one under way. What was ticked off is left out.
    var ready: [Ready] {
        let left = item.run.steps.filter { !$0.isSettled }
        guard !item.run.isEnded, let current = left.first else { return [] }
        let steps = left.map(\.step)
        return steps.readyAhead.filter { $0.index > 0 && !item.isReady($0.id) }.map { ahead in
            let number = item.run.number(of: left[ahead.index])
            let lead = leads.seconds(ahead.preparation.kind)
            guard ahead.untimed.isEmpty else {
                // Nobody knows when that step comes, so this is said as the last step without a time starts.
                let starts = ahead.untimed.last == current.step.id
                return Ready(ahead: ahead, number: number, due: starts ? item.run.stepOpenedAt : nil, startBy: nil, needed: nil)
            }
            let rest = ahead.knownTime.value(in: .seconds) - current.step.timedSeconds
            if let ends = currentEnds {
                let needed = ends.addingTimeInterval(rest)
                let start = needed.addingTimeInterval(-lead)
                return Ready(ahead: ahead, number: number, due: start, startBy: start, needed: needed)
            }
            // The timer isn't running, so the clock time is open. If even the shortest wait is within the
            // lead time, it is time now.
            let soonest = (timer?.timeLeft(at: date) ?? current.step.timedSeconds) + rest
            return Ready(ahead: ahead, number: number, due: soonest <= lead ? item.run.stepOpenedAt : nil, startBy: nil, needed: nil)
        }
    }

    /// When the timer of the step under way ends. Nil while it is paused, held or not started, and
    /// once it is over, since the next step then waits for the person.
    var currentEnds: Date? {
        guard let timer, timer.phase(at: date) == .running else { return nil }
        return timer.estimatedFinish(at: date)
    }
}

private extension TimerRun {
    func timeLeft(at date: Date) -> TimeInterval? {
        phase(at: date) == .finished ? 0 : estimatedFinish(at: date).map { max(0, $0.timeIntervalSince(date)) }
    }
}

extension ProtocolRun {
    /// The step under way, also while an earlier one is on screen.
    var firstToDo: RunStep? { steps.first { !$0.isSettled } }

    /// When the step under way became the one to do.
    var stepOpenedAt: Date {
        let settled = steps.compactMap { step -> Date? in
            switch step.outcome {
            case .pending: nil
            case .done(let at), .skipped(_, let at), .stopped(_, let at): at
            }
        }
        let reopened = changes.compactMap { change -> Date? in
            if case .reopened = change.kind { change.at } else { nil }
        }
        return (settled + reopened + [startedAt]).max() ?? startedAt
    }
}

/// What someone wrote on a step in an earlier run.
struct EarlierNote: Hashable, Sendable {
    let words: [String]
    let at: Date
}

extension Collection where Element == FollowedRun {
    /// From the latest run before this one with a note on the same step. Any attempt at the step counts.
    func note(on step: ProtocolStep.ID, before run: ProtocolRun) -> EarlierNote? {
        filter { $0.run.isEnded && $0.id != run.id && $0.run.protocolID == run.protocolID && $0.run.startedAt < run.startedAt }
            .sorted { $0.run.startedAt > $1.run.startedAt }
            .lazy.compactMap { $0.run.note(on: step) }.first
    }
}

private extension ProtocolRun {
    func note(on step: ProtocolStep.ID) -> EarlierNote? {
        let attempts = Set(steps.filter { $0.step.id == step }.map(\.id))
        let notes = changes.compactMap { change -> (String, Date)? in
            if case .noted(let noted?, let text) = change.kind, attempts.contains(noted) { (text, change.at) } else { nil }
        }
        return notes.last.map { EarlierNote(words: notes.map(\.0), at: $0.1) }
    }
}
