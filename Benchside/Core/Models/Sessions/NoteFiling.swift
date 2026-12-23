import Foundation

/// Where a note is filed.
enum NoteHome: Hashable, Sendable {
    /// Nobody picked anything. It is wherever its session is, and a note without a session is loose.
    case asSession
    /// The person picked this for the one note, so nothing else may move it. Nil is Loose pages.
    case chosen(UUID?)
}

/// The topic each note is in. The Notebook and the search both ask this, so they always agree.
struct NoteFiling: Sendable {
    private let topics: TopicList
    /// The topics of the sessions, by note.
    private let sessions: [LogEntry.ID: UUID]

    init(sessions: [Session], topics: TopicList) {
        self.topics = topics
        var homes: [LogEntry.ID: UUID] = [:]
        for session in sessions {
            guard let topic = topics[session.topic]?.id else { continue }
            for entry in session.entries where entry.isNote { homes[entry.id] = topic }
        }
        self.sessions = homes
    }

    /// Nil for a loose note. One whose topic is gone counts as loose too.
    func topic(of note: LogEntry) -> UUID? {
        switch note.home {
        case .asSession: sessions[note.id]
        case .chosen(let id): topics[id]?.id
        }
    }
}

/// What a note mostly is, so each one has a single place when they are sorted by kind.
enum NoteKind: String, CaseIterable, Sendable {
    case question, toDo, idea, dayEnd, dump, plain, calculation

    /// With several tags, the first in the order above counts.
    init(_ entry: LogEntry) {
        guard let tags = entry.note?.tags else {
            self = .calculation
            return
        }
        let order: [(Note.Tag, NoteKind)] = [
            (.question, .question), (.toDo, .toDo), (.idea, .idea), (.dayEnd, .dayEnd), (.dump, .dump),
        ]
        self = order.first { tags.contains($0.0) }?.1 ?? .plain
    }
}
