import Foundation

/// Where someone stopped, for the first look after a few days away.
struct CatchUp: Hashable, Sendable {
    /// This app's own choice. From Friday to Monday is three days.
    static let daysAway = 3

    /// The last thing written down anywhere.
    let lastActivity: Date
    /// Nil if there have only been loose notes.
    let session: Session?
    let toDos: Int
    let questions: Int
    let runs: [FollowedRun]
    let timers: [LooseEnd]

    /// Nil if there was no gap, nothing is there to show, or this one was already put away.
    init?(
        sessions: [Session], notes: [LogEntry], toDos: Int, questions: Int, runs: [FollowedRun], timers: TimerSet,
        putAway: Date?, now: Date, zone: TimeZone = .current
    ) {
        let open = runs.filter { !$0.run.isEnded }
        let moments = sessions.flatMap { [$0.lastActivity, $0.endedAt].compactMap(\.self) } + notes.map(\.at) + runs.map(\.lastActivity)
        guard let last = moments.max(), last <= now else { return nil }
        // A saved date can come back a hair different.
        if let putAway, putAway.addingTimeInterval(1) >= last { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: last), to: calendar.startOfDay(for: now)).day ?? 0
        guard days >= Self.daysAway else { return nil }
        lastActivity = last
        session = sessions.max { $0.startedAt < $1.startedAt }
        self.toDos = toDos
        self.questions = questions
        self.runs = open.sorted { $0.lastActivity > $1.lastActivity }
        self.timers = Session.looseEnds(timers, at: now)
        guard session != nil || toDos + questions > 0 || !self.runs.isEmpty || !self.timers.isEmpty else { return nil }
    }
}

extension FollowedRun {
    /// The last time a step was marked or something was changed.
    var lastActivity: Date {
        let steps = run.steps.compactMap { step -> Date? in
            switch step.outcome {
            case .pending: nil
            case .done(let date), .skipped(_, let date), .stopped(_, let date): date
            }
        }
        return (steps + run.changes.map(\.at) + [run.startedAt, run.endedAt].compactMap(\.self)).max() ?? run.startedAt
    }
}
