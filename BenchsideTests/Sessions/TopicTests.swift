import Foundation
import SwiftData
import Testing

@testable import Benchside

@MainActor @Suite struct TopicTests {
    private final class Clock { var now = ProtocolFixtures.start }

    private let clock = Clock()
    private let log: SessionLog
    private let topicStore = FakeItemStore<Topic>()
    private let book: TopicBook
    private let mini = UUID()
    private let gel = UUID()

    init() {
        let clock = clock
        log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { clock.now })
        book = TopicBook(keeper: ItemKeeper(store: topicStore), log: log)
    }

    /// A whole session that did one step of each protocol.
    @discardableResult private func run(_ protocols: [(UUID?, String)]) throws -> Session.ID {
        clock.now += 3600
        log.start()
        for (id, name) in protocols {
            let step = RunStep(id: UUID(), step: ProtocolStep(name: "Spin"), planned: nil, outcome: .done(at: clock.now))
            log.add(.step(StepEvent(run: UUID(), protocolName: name, step: step, protocolID: id)))
        }
        return try #require(log.end()?.id)
    }

    private func topic(_ id: Session.ID) -> String? { book.list[log[id]?.topic]?.name }

    private func suggestion(_ id: Session.ID) -> TopicFiler.Suggestion? { log[id].flatMap(book.suggestion) }

    // MARK: Filing by itself

    @Test func aProtocolFilesItsSessions() throws {
        let first = try run([(mini, "Miniprep")])
        #expect(topic(first) == "Miniprep")
        var made = try #require(book.list.all.first)
        made.name = "Plasmids"
        book.put(made)
        // Another name for the protocol or the topic changes nothing.
        let second = try run([(mini, "Miniprep v2")])
        #expect(topic(second) == "Plasmids")
        #expect(book.list.all.count == 1)
        #expect(topicStore.saved.count == 1)
    }

    @Test func aTopicWithThatNameIsUsed() throws {
        book.put(Topic(name: "miniprep"))
        #expect(topic(try run([(mini, "Miniprep")])) == "miniprep")
        #expect(book.list.all.count == 1)
    }

    @Test func twoProtocolsAreOnlyASuggestion() throws {
        try run([(mini, "Miniprep")])
        try run([(gel, "Gel")])
        let both = try run([(gel, "Gel"), (mini, "Miniprep")])
        #expect(log[both]?.topic == nil)
        let offered = try #require(suggestion(both))
        book.accept(offered, for: both)
        #expect(topic(both) == "Gel")
        #expect(log[both]?.isTopicChosen == true)
    }

    @Test func nothingIsFiledWithoutAKnownProtocol() throws {
        for steps in [[], [(nil, "Miniprep")]] as [[(UUID?, String)]] {
            let session = try run(steps)
            #expect(log[session]?.topic == nil)
            #expect(suggestion(session) == nil)
        }
        #expect(book.list.all.isEmpty)
    }

    @Test func whatThePersonChoseStays() throws {
        let mine = Topic(name: "Thesis")
        book.put(mine)
        clock.now += 3600
        log.start()
        let id = try #require(log.current?.id)
        book.file(id, in: mine.id)
        let step = RunStep(id: UUID(), step: ProtocolStep(name: "Spin"), planned: nil, outcome: .done(at: clock.now))
        log.add(.step(StepEvent(run: UUID(), protocolName: "Miniprep", step: step, protocolID: mini)))
        log.end()
        #expect(topic(id) == "Thesis")
        book.file(id, in: nil)
        #expect(book.loose.map(\.id) == [id])
        #expect(suggestion(id) == nil)
    }

    // MARK: Changing topics

    @Test func deletingATopicKeepsItsSessions() throws {
        let session = try run([(mini, "Miniprep")])
        let old = try #require(book.list.all.first)
        let inner = Topic(name: "Failed ones", inside: old.id)
        book.put(inner)
        book.remove(old.id)
        #expect(log.past.map(\.id) == [session])
        #expect(book.loose.map(\.id) == [session])
        #expect(book.list.top.map(\.name) == ["Failed ones"])
        // It does not come back by itself.
        let next = try run([(mini, "Miniprep")])
        #expect(log[next]?.topic == nil)
        #expect(suggestion(next) == .new(mini, name: "Miniprep"))

        try #require(book.offer).undo()
        #expect(topic(session) == "Miniprep")
        #expect(log[session]?.isTopicChosen == false)
        #expect(book.list.topics(in: old.id).map(\.name) == ["Failed ones"])
        #expect(topic(try run([(mini, "Miniprep")])) == "Miniprep")
    }

    @Test func mergingMovesEverythingAndCanBeUndone() throws {
        let (a, b) = (try run([(mini, "Miniprep")]), try run([(gel, "Gel")]))
        let (from, to) = (try #require(log[a]?.topic), try #require(log[b]?.topic))
        book.merge(from, into: to)
        #expect(topic(a) == "Gel")
        #expect(topic(try run([(mini, "Miniprep")])) == "Gel")
        let undo = try #require(book.offer).undo
        book.file(b, in: nil)
        undo()
        #expect(topic(a) == "Miniprep")
        #expect(topic(b) == nil)
        #expect(book.list.topic(of: gel)?.name == "Gel")
        #expect(topic(try run([(mini, "Miniprep")])) == "Miniprep")
    }

    @Test func thereAreOnlyTwoLevels() throws {
        let top = Topic(name: "Cloning")
        let inner = Topic(name: "Miniprep", inside: top.id)
        let other = Topic(name: "Cells")
        let list = TopicList([top, inner, other])
        #expect(list.label(inner.id) == "Cloning, Miniprep")
        #expect(!list.canPut(other.id, inside: inner.id))
        #expect(!list.canPut(top.id, inside: other.id))
        #expect(!list.canPut(other.id, inside: other.id))
        #expect(list.canPut(inner.id, inside: other.id))
        #expect(list.canMerge(top.id) == [other])
        #expect(list.canMerge(inner.id) == [other, top])

        var draft = TopicDraft()
        #expect(throws: TopicDraft.Problem.noName) { try draft.topic(in: list) }
        draft.name = "cloning"
        #expect(throws: TopicDraft.Problem.twin) { try draft.topic(in: list) }
        draft.inside = other.id
        #expect(try draft.topic(in: list).inside == other.id)
        draft.inside = inner.id
        #expect(throws: TopicDraft.Problem.tooDeep) { try draft.topic(in: list) }
    }

    /// Two topics inside each other must not vanish from the Notebook.
    @Test func aDamagedFileHidesNothing() {
        let (a, b) = (UUID(), UUID())
        let loop = TopicList([Topic(id: a, name: "A", inside: b), Topic(id: b, name: "B", inside: a), Topic(name: "C", inside: UUID())])
        #expect(loop.outline.map(\.name) == ["A", "B", "C"])
    }

    // MARK: The record

    /// Goes through a real database, with a session as it was saved before there were topics.
    @Test func oldSessionsOpenAsLoosePages() throws {
        let container = try ItemFile.sessions.container(inMemory: true)
        let id = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001"))
        let context = ModelContext(container)
        context.insert(StoredItem(id: id, created: .now, data: Data(SavedSessionTests.saved.utf8)))
        try context.save()
        let log = SessionLog(sessions: ItemStore<Session>(container: container), notes: FakeItemStore<LogEntry>())
        let book = TopicBook(keeper: ItemKeeper(store: FakeItemStore<Topic>()), log: log)
        #expect(log.unreadable == 0)
        #expect(book.loose.map(\.id) == [id])
        #expect(log[id]?.entries.count == 6)
        #expect(log[id]?.bottlesUsed.map(\.name) == ["Amp, door"])
        #expect(log[id]?.protocolsRun == [ProtocolMark(id: nil, name: "Example")])
        let topic = Topic(name: "Old work")
        book.put(topic)
        book.file(id, in: topic.id)
        let again = SessionLog(sessions: ItemStore<Session>(container: container), notes: FakeItemStore<LogEntry>())
        #expect(again[id]?.topic == topic.id)
        #expect(again[id]?.entries == log[id]?.entries)
    }

    @Test func sessionsAreFoundByProtocol() throws {
        let old = try run([(nil, "Miniprep")])
        let new = try run([(mini, "Miniprep"), (gel, "Gel")])
        let renamed = try run([(mini, "Miniprep v2")])
        let shelves = ProtocolShelf.all(from: log.all)
        #expect(shelves.map(\.name) == ["Miniprep v2", "Gel"])
        #expect(shelves[0].sessions.map(\.id) == [renamed, new, old])
        #expect(shelves[1].id == .saved(gel))
    }
}
