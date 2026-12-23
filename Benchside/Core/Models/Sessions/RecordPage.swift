import Foundation

/// One page in the Notebook's record: a session, or a protocol that was followed without one.
/// Nothing here is saved. A run already keeps its own steps, notes and timers.
enum RecordPage: Identifiable, Hashable, Sendable {
    case session(Session)
    case run(FollowedRun)

    var id: UUID {
        switch self {
        case .session(let session): session.id
        case .run(let item): item.id
        }
    }

    var startedAt: Date {
        switch self {
        case .session(let session): session.startedAt
        case .run(let item): item.run.startedAt
        }
    }

    /// Newest first. Give it the runs from `outside`, or a run is here twice.
    static func all(_ sessions: [Session], _ runs: [FollowedRun]) -> [RecordPage] {
        (sessions.map(RecordPage.session) + runs.map(RecordPage.run)).sorted { $0.startedAt > $1.startedAt }
    }
}

extension FollowedRun {
    /// Something was done in it. One that was only opened and closed again is no record.
    var hasRecord: Bool { run.steps.contains(where: \.isSettled) || run.hasNotes || !timers.isEmpty }
}

extension [FollowedRun] {
    /// The runs that need a page of their own. One with steps in a session is found there, and so is one
    /// that began in a session and has no step marked yet.
    func outside(_ sessions: [Session]) -> [FollowedRun] {
        let inside = Set(sessions.flatMap(\.runs))
        return filter { item in
            guard item.hasRecord, !inside.contains(item.id) else { return false }
            if item.run.steps.contains(where: \.isSettled) { return true }
            let start = item.run.startedAt
            return !sessions.contains { $0.startedAt <= start && start <= $0.endedAt ?? .distantFuture }
        }
    }
}
