import Foundation
import Observation

/// The topics, together with the sessions and notes filed in them. No change here ever deletes one.
@MainActor @Observable final class TopicBook {
    let keeper: ItemKeeper<Topic>
    private let log: SessionLog
    /// The way back from the last change, for as long as Undo is offered.
    var offer: UndoOffer?

    init(keeper: ItemKeeper<Topic>, log: SessionLog) {
        self.keeper = keeper
        self.log = log
        log.whenEnded = { [weak self] in self?.fileItself($0) }
    }

    var list: TopicList { TopicList(keeper.items) }

    /// Newest first. Those in smaller topics are not counted.
    func sessions(in id: UUID) -> [Session] { log.all.filter { $0.topic == id } }
    /// A session whose topic is gone counts as loose too.
    var loose: [Session] { log.past.filter { list[$0.topic] == nil } }

    /// Each note once, newest first. The ones in this topic's sessions are here too. Nil is Loose pages.
    func notes(in id: UUID?) -> [LogEntry] {
        let filing = filing
        return log.notes.filter { filing.topic(of: $0) == id }
    }
    /// How many `notes(in:)` has, for every topic at once.
    var noteCounts: [UUID?: Int] {
        let filing = filing
        return log.notes.reduce(into: [:]) { $0[filing.topic(of: $1), default: 0] += 1 }
    }
    var filing: NoteFiling { NoteFiling(sessions: log.all, topics: list) }

    func suggestion(for session: Session) -> TopicFiler.Suggestion? {
        guard session.isEnded, case .suggest(let suggestion) = advice(for: session) else { return nil }
        return suggestion
    }

    /// For a session without a saved protocol. The names are tried first, then Apple's model if the phone
    /// has one. It is only a suggestion, and nothing is filed by it.
    func guess(for session: Session, picker: (any TopicPicking)? = OnDeviceWriter.topicPicker()) async -> TopicFiler.Suggestion? {
        guard let guess = TopicGuess(session, topics: list) else { return nil }
        if let id = guess.byName { return .topic(id) }
        guard let picker, let question = guess.question, let answer = await picker.pick(question) else { return nil }
        return guess.topic(from: answer).map { .topic($0) }
    }

    private func advice(for session: Session) -> TopicFiler.Advice {
        TopicFiler(topics: list, sessions: log.all).advice(for: session)
    }

    // MARK: Filing

    private func fileItself(_ session: Session) {
        switch advice(for: session) {
        case .file(let topic, let id):
            add(id, to: topic)
            log.file(session.id, in: topic, isChosen: false)
        case .make(let id, let name): log.file(session.id, in: make(name, for: id), isChosen: false)
        case .suggest, .nothing: break
        }
    }

    /// Puts a session where the person says. Nil is Loose pages, and counts as a choice too.
    func file(_ session: Session.ID, in topic: UUID?) { log.file(session, in: list[topic]?.id, isChosen: true) }

    func file(note: LogEntry.ID, _ home: NoteHome) {
        if case .chosen(let topic) = home { log.file(note: note, .chosen(list[topic]?.id)) } else { log.file(note: note, home) }
    }

    func accept(_ suggestion: TopicFiler.Suggestion, for session: Session.ID) {
        switch suggestion {
        case .topic(let id): file(session, in: id)
        case .new(let id, let name): file(session, in: list.named(name).first?.id ?? make(name, for: id))
        }
    }

    private func make(_ name: String, for protocolID: UUID) -> UUID {
        let topic = Topic(name: name, protocols: [protocolID])
        keeper.put(topic)
        return topic.id
    }

    private func add(_ protocolID: UUID, to id: UUID) {
        guard var topic = keeper[id], topic.protocols.insert(protocolID).inserted else { return }
        keeper.put(topic)
    }

    // MARK: Changing topics

    func put(_ topic: Topic) { keeper.put(topic) }

    /// Its sessions and notes go to Loose pages, and the topics in it stand alone.
    func remove(_ id: UUID) {
        guard let topic = keeper[id] else { return }
        take(topic, into: nil, words: Copy.text("topic.deleted", topic.name))
    }

    /// Everything in it goes to the other one, and so do later sessions of its protocols.
    func merge(_ id: UUID, into other: UUID) {
        guard let topic = keeper[id], let target = keeper[other], list.canMerge(id).contains(target) else { return }
        take(topic, into: target, words: Copy.text("topic.merged", topic.name, target.name))
    }

    private func take(_ topic: Topic, into target: Topic?, words: String) {
        let sessions = sessions(in: topic.id)
        // The other notes in it go wherever their session goes.
        let notes = log.notes.filter { $0.home == .chosen(topic.id) }.map(\.id)
        let inner = list.topics(in: topic.id).map(\.id)
        for session in sessions { log.file(session.id, in: target?.id, isChosen: target == nil || session.isTopicChosen) }
        for note in notes { log.file(note: note, .chosen(target?.id)) }
        if var target {
            target.protocols.formUnion(topic.protocols)
            keeper.put(target)
        }
        for id in inner { put(id, inside: target?.id) }
        keeper.remove(topic.id)
        offer = UndoOffer(words: words) { [self] in
            keeper.put(topic)
            if let target, var now = keeper[target.id] {
                now.protocols.subtract(topic.protocols.subtracting(target.protocols))
                keeper.put(now)
            }
            for id in inner { put(id, inside: topic.id) }
            // Only what is still where this put it. Anything moved since stays where it is.
            for old in sessions where log[old.id]?.topic == target?.id {
                log.file(old.id, in: topic.id, isChosen: old.isTopicChosen)
            }
            for note in notes where log.entry(note)?.home == .chosen(target?.id) { log.file(note: note, .chosen(topic.id)) }
        }
    }

    private func put(_ id: UUID, inside parent: UUID?) {
        guard var topic = keeper[id] else { return }
        topic.inside = parent
        keeper.put(topic)
    }
}
