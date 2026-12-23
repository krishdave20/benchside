import Foundation

/// A divider in the Notebook. It holds sessions and notes, and can hold smaller topics, but no
/// deeper.
///
/// A session keeps the id of its topic, so a new name shows everywhere.
struct Topic: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    var name: String
    /// The topic this one is in. Nil for one that stands alone.
    var inside: UUID?
    /// Saved protocols whose sessions go here by themselves.
    var protocols: Set<UUID>

    init(id: UUID = UUID(), name: String, inside: UUID? = nil, protocols: Set<UUID> = []) {
        self.id = id
        self.name = name
        self.inside = inside
        self.protocols = protocols
    }
}

/// Questions about all topics. A damaged file could hold a loop or a third level. A topic like that
/// counts as one that stands alone, so nothing is ever out of sight.
struct TopicList: Hashable, Sendable {
    let all: [Topic]

    init(_ all: [Topic] = []) { self.all = all }

    subscript(id: UUID?) -> Topic? { id.flatMap { id in all.first { $0.id == id } } }

    func parent(of id: UUID?) -> Topic? {
        guard let topic = self[id], let parent = self[topic.inside], parent.id != topic.id,
            self[parent.inside] == nil else { return nil }
        return parent
    }

    /// By name.
    var top: [Topic] { all.filter { parent(of: $0.id) == nil }.sorted(by: Self.byName) }
    func topics(in id: UUID) -> [Topic] { all.filter { parent(of: $0.id)?.id == id }.sorted(by: Self.byName) }
    /// Every topic once, each followed by the ones in it.
    var outline: [Topic] { top.flatMap { [$0] + topics(in: $0.id) } }

    /// "Cloning, Miniprep". Nil if there is no such topic, which reads the same as none.
    func label(_ id: UUID?) -> String? {
        guard let topic = self[id] else { return nil }
        return [parent(of: id)?.name, topic.name].compactMap(\.self).joined(separator: ", ")
    }

    func topic(of protocolID: UUID) -> Topic? { all.first { $0.protocols.contains(protocolID) } }

    func named(_ name: String) -> [Topic] { all.filter { Location.isSameName($0.name, name) } }

    /// False if that would make a third level, or put a topic inside itself.
    func canPut(_ id: UUID, inside other: UUID?) -> Bool {
        guard let other = self[other] else { return true }
        return other.id != id && parent(of: other.id) == nil && topics(in: id).isEmpty
    }

    /// The topics that this one can become part of.
    func canMerge(_ id: UUID) -> [Topic] {
        let hasTopics = !topics(in: id).isEmpty
        return outline.filter { $0.id != id && !(hasTopics && parent(of: $0.id) != nil) }
    }

    private static func byName(_ a: Topic, _ b: Topic) -> Bool {
        a.name.lowercased().localizedStandardCompare(b.name.lowercased()) == .orderedAscending
    }
}

/// A topic that is being typed in.
struct TopicDraft: Equatable, Identifiable {
    enum Problem: Error, Hashable { case noName, twin, tooDeep }

    let id: UUID
    var name = ""
    var inside: UUID?
    let isNew: Bool

    init(inside: UUID? = nil) {
        id = UUID()
        self.inside = inside
        isNew = true
    }

    init(_ topic: Topic) {
        id = topic.id
        name = topic.name
        inside = topic.inside
        isNew = false
    }

    func topic(in list: TopicList) throws -> Topic {
        guard let name = name.nilIfBlank else { throw Problem.noName }
        // A parent that has been deleted counts as none.
        let parent = list[inside]?.id
        guard list.canPut(id, inside: parent) else { throw Problem.tooDeep }
        guard !list.named(name).contains(where: { $0.id != id && list.parent(of: $0.id)?.id == parent }) else {
            throw Problem.twin
        }
        return Topic(id: id, name: name, inside: parent, protocols: list[id]?.protocols ?? [])
    }
}
