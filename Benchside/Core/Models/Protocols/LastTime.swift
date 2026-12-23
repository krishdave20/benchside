import Foundation

/// What a new run takes along from an earlier one, besides the steps: the calculations and the
/// timers started by hand. They are there to look at and to start. They are not written into the
/// new record, because nobody has worked them out again.
struct LastTime: Hashable, Codable, Sendable {
    struct OwnTimer: Hashable, Codable, Sendable {
        let name: String?
        let program: TimerProgram
    }

    let run: ProtocolRun.ID
    let startedAt: Date
    let calculations: [LoggedCalculation]
    let timers: [OwnTimer]
    /// To see which bottles they were. The new run starts without any. Nil if none were picked, and in
    /// runs saved before this.
    let bottles: [UsedBottle]?

    var isEmpty: Bool { calculations.isEmpty && timers.isEmpty && bottles == nil }

    /// Looks through the sessions this run was part of. If a session had other runs too, only what
    /// happened during this one counts.
    init(of item: FollowedRun, in sessions: [Session]) {
        run = item.id
        startedAt = item.run.startedAt
        bottles = item.bottles.flatMap { $0.isEmpty ? nil : $0 }
        let stepTimers = Set(item.timers.values)
        var calculations: [LoggedCalculation] = []
        var timers: [OwnTimer] = []
        for session in sessions.sorted(by: { $0.startedAt < $1.startedAt }) {
            let runs = session.runs
            guard runs.contains(item.id) else { continue }
            let during = item.run.startedAt...max(item.run.startedAt, item.run.endedAt ?? .distantFuture)
            for entry in session.entries where runs.count == 1 || during.contains(entry.at) {
                switch entry.content {
                case .calculation(let made):
                    if !calculations.contains(made) { calculations.append(made) }
                case .timer(let event):
                    guard case .started(let program) = event.kind, !stepTimers.contains(event.timer) else { continue }
                    let timer = OwnTimer(name: event.name, program: program)
                    if !timers.contains(timer) { timers.append(timer) }
                case .note, .step, .reading: continue
                }
            }
        }
        // A repeat where nothing new was worked out still used the numbers it was given.
        self.calculations = calculations.isEmpty ? item.last?.calculations ?? [] : calculations
        self.timers = timers.isEmpty ? item.last?.timers ?? [] : timers
    }
}

extension Session {
    /// The runs with a step in this session, in the order they first appear.
    var runs: [ProtocolRun.ID] {
        entries.reduce(into: []) { runs, entry in
            if case .step(let event) = entry.content, !runs.contains(event.run) { runs.append(event.run) }
        }
    }
}
