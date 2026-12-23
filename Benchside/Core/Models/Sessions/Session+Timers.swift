import Foundation

/// Something still going when a session ends. More kinds come with the features that need them.
enum LooseEnd: Hashable, Sendable {
    /// The date is nil if someone has to end it, or if it is paused.
    case timer(TimerRun.ID, name: String?, endsAt: Date?)
}

extension Session {
    /// Every timer still going, whether or not it was started in this session.
    static func looseEnds(_ timers: TimerSet, at date: Date) -> [LooseEnd] {
        timers.inOrder(at: date).filter { $0.phase(at: date) != .finished }.map { run in
            let isRunning = run.phase(at: date) == .running
            return .timer(run.id, name: run.name, endsAt: isRunning ? run.estimatedFinish(at: date) : nil)
        }
    }

    /// Quiet for a long time, with nothing left to wait for. The app then asks. It never ends a
    /// session by itself.
    func looksForgotten(_ timers: TimerSet, at date: Date) -> Bool {
        !isEnded && date.timeIntervalSince(lastActivity) >= Self.quietLimit
            && !timers.runs.contains { $0.phase(at: date) == .running }
    }

    /// Writes down what happened to the timers between two looks at the board.
    mutating func follow(_ timers: TimerSet, from before: TimerSet, at date: Date) throws {
        for run in timers.runs where before[run.id] == nil {
            try add(LogEntry(.timer(TimerEvent(timer: run.id, name: run.name, kind: .started(run.program))), at: date))
        }
        for run in before.runs where timers[run.id] == nil && isFollowing(run.id) {
            let finish = run.timedStepsEnded(at: date)
            try add(LogEntry(
                .timer(TimerEvent(timer: run.id, name: run.name, kind: finish == nil ? .stopped : .finished)),
                at: finish ?? date))
        }
        for run in timers.runs where isFollowing(run.id) {
            guard let finish = run.timedStepsEnded(at: date) else { continue }
            try add(LogEntry(.timer(TimerEvent(timer: run.id, name: run.name, kind: .finished)), at: finish))
        }
    }

    /// Started in this session, with no end written down yet, and nothing about it deleted.
    private func isFollowing(_ id: TimerRun.ID) -> Bool {
        if forgottenTimers?.contains(id) == true { return false }
        let events = entries.compactMap { if case .timer(let event) = $0.content, event.timer == id { event } else { nil } }
        return !events.isEmpty && events.allSatisfy { if case .started = $0.kind { true } else { false } }
    }
}

extension TimerRun {
    /// When the last timed step ended. Nil if that has not happened yet, or is not known because
    /// the timer is paused. A hold at the very end, such as 4 °C after a PCR, does not count.
    func timedStepsEnded(at date: Date) -> Date? {
        let places = places
        guard !isPaused, let last = places.lastIndex(where: { $0.seconds != nil }) else { return nil }
        let now = position(at: date, in: places)
        return now.index > last ? max(date, anchor).addingTimeInterval(-now.elapsed) : nil
    }
}
