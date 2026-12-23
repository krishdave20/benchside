import Foundation

/// Decides where a session goes when it ends. Only a saved protocol files a session by itself.
/// Anything less certain is a suggestion, and a topic the person chose is never changed.
struct TopicFiler: Sendable {
    enum Suggestion: Hashable, Sendable {
        case topic(UUID)
        /// A new topic, named after this protocol.
        case new(UUID, name: String)
    }

    enum Advice: Hashable, Sendable {
        /// The protocol belongs there from now on, if it did not already.
        case file(UUID, for: UUID)
        case make(UUID, name: String)
        case suggest(Suggestion)
        case nothing
    }

    let topics: TopicList
    /// Every session. Those of the same protocol show whether the person took it out of a topic.
    let sessions: [Session]

    func advice(for session: Session) -> Advice {
        guard !session.isTopicChosen, topics[session.topic] == nil else { return .nothing }
        let marks = session.protocolsRun
        // Older steps were saved without the protocol's id. A name alone is not enough to file by.
        let known = marks.compactMap { mark in mark.id.map { (id: $0, name: mark.name) } }
        guard let first = known.first else { return .nothing }
        let homes = known.map { topics.topic(of: $0.id)?.id }
        if known.count == marks.count, Set(homes).count == 1 {
            if let home = homes[0] { return .file(home, for: first.id) }
            if known.count == 1, !wasTakenOut(first.id, before: session) {
                let same = topics.named(first.name)
                return same.count == 1 ? .file(same[0].id, for: first.id) : .make(first.id, name: first.name)
            }
        }
        if let home = homes.compactMap(\.self).first { return .suggest(.topic(home)) }
        return .suggest(.new(first.id, name: first.name))
    }

    /// True if the last session with only this protocol was put in Loose pages by the person, or
    /// ended up there because they deleted its topic. Making the topic again would undo that.
    private func wasTakenOut(_ id: UUID, before session: Session) -> Bool {
        let last = sessions.filter { $0.id != session.id && $0.isEnded && $0.protocolsRun.map(\.id) == [id] }
            .max { $0.startedAt < $1.startedAt }
        return last.map { $0.isTopicChosen && topics[$0.topic] == nil } ?? false
    }
}
