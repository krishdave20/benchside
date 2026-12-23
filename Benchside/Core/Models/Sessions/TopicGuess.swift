import Foundation

/// A topic to suggest for a session that ran no saved protocol, from what was written down in it.
///
/// It only ever picks one of the person's own topics. The names are looked for first. What Apple's
/// model answers is read here too, and counts only if it is the number of a topic on the list.
struct TopicGuess: Sendable {
    /// More than this would not fit in what the model can read. This app's own choice.
    private static let mostTopics = 40
    private static let mostLetters = 1200

    private let topics: TopicList
    private let texts: [String]

    /// Nil if there is nothing to suggest, or no need to.
    init?(_ session: Session, topics: TopicList) {
        guard session.isEnded, !session.isTopicChosen, topics[session.topic] == nil, !topics.all.isEmpty else { return nil }
        // A saved protocol decides by itself, in `TopicFiler`.
        guard session.protocolsRun.allSatisfy({ $0.id == nil }) else { return nil }
        // Brain dumps are private, so nothing is read out of them.
        let notes = session.entries.compactMap(\.note).filter { !$0.tags.contains(.dump) }.map(\.text)
        // Each text once, the title first.
        texts = (session.searchTexts + notes).compactMap(\.nilIfBlank).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
        guard !texts.isEmpty else { return nil }
        self.topics = topics
    }

    /// The one topic whose whole name was written down. Nil if there are two. A smaller topic counts
    /// before the one it is in.
    var byName: Topic.ID? {
        let written = Set(texts.flatMap(Self.words))
        let found = topics.outline.filter { topic in
            let name = Self.words(topic.name)
            return !name.isEmpty && name.allSatisfy(written.contains)
        }
        let parents = Set(found.compactMap { topics.parent(of: $0.id)?.id })
        let left = found.filter { !parents.contains($0.id) }
        return left.count == 1 ? left[0].id : nil
    }

    /// What the model gets to read: the topics with a number each, and the text. Nil if there are too many.
    var question: String? {
        let outline = topics.outline
        guard outline.count <= Self.mostTopics else { return nil }
        let list = outline.enumerated().map { "\($0 + 1). \(topics.label($1.id) ?? $1.name)" }
        return "Folders:\n\(list.joined(separator: "\n"))\n\nRecord:\n\(texts.joined(separator: "\n").prefix(Self.mostLetters))"
    }

    /// Nil unless the answer is only a number, and a topic has it.
    func topic(from answer: String) -> Topic.ID? {
        let outline = topics.outline
        guard let number = Int(answer.trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "."))),
            (1...outline.count).contains(number) else { return nil }
        return outline[number - 1].id
    }

    private static func words(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil).lowercased()
            .split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
}
