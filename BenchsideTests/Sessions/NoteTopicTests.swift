import Foundation
import Lexicon
import SwiftData
import Testing

@testable import Benchside

@MainActor @Suite struct NoteTopicTests {
    private final class Clock { var now = ProtocolFixtures.start }

    private let clock = Clock()
    private let log: SessionLog
    private let book: TopicBook
    private let cloning = Topic(name: "Cloning")
    private let cells = Topic(name: "Cells")

    init() {
        let clock = clock
        log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { clock.now })
        book = TopicBook(keeper: ItemKeeper(store: FakeItemStore<Topic>()), log: log)
        book.put(cloning)
        book.put(cells)
    }

    @discardableResult private func write(_ text: String, tags: Set<Note.Tag> = []) throws -> LogEntry.ID {
        clock.now += 60
        return try #require(log.writeNote(text, tags: tags))
    }

    /// An ended session in Cloning, with one note.
    private func session(_ text: String) throws -> (session: Session.ID, note: LogEntry.ID) {
        log.start()
        let note = try write(text)
        let id = try #require(log.end()?.id)
        book.file(id, in: cloning.id)
        return (id, note)
    }

    private func texts(_ topic: Topic?) -> [String] { book.notes(in: topic?.id).compactMap { $0.note?.text } }

    // MARK: Filing

    @Test func aNoteFollowsItsSession() throws {
        let (session, _) = try session("Colonies")
        try write("Loose one")
        #expect(texts(cloning) == ["Colonies"])
        #expect(texts(nil) == ["Loose one"])
        book.file(session, in: cells.id)
        #expect(texts(cells) == ["Colonies"])
        #expect(texts(cloning).isEmpty)
    }

    @Test func whatThePersonPickedForANoteStays() throws {
        let (session, note) = try session("Colonies")
        book.file(note: note, .chosen(cells.id))
        book.file(session, in: nil)
        book.file(session, in: cloning.id)
        #expect(log.editNote(note, text: "Two colonies", tags: [.idea]))
        #expect(texts(cells) == ["Two colonies"])
        #expect(texts(cloning).isEmpty)
        // Loose pages is a choice like the others.
        book.file(note: note, .chosen(nil))
        #expect(texts(nil) == ["Two colonies"])
        book.file(note: note, .asSession)
        #expect(texts(cloning) == ["Two colonies"])
    }

    @Test func filingASessionByItsProtocolLeavesAPickedNote() throws {
        let mini = UUID()
        log.start()
        let picked = try write("For the cells")
        try write("Pellet was small")
        book.file(note: picked, .chosen(cells.id))
        let step = RunStep(id: UUID(), step: ProtocolStep(name: "Spin"), planned: nil, outcome: .done(at: clock.now))
        log.add(.step(StepEvent(run: UUID(), protocolName: "Miniprep", step: step, protocolID: mini)))
        log.end()
        #expect(texts(book.list.topic(of: mini)) == ["Pellet was small"])
        #expect(texts(cells) == ["For the cells"])
    }

    @Test func aNewNoteCanBeFiledAsItIsWritten() throws {
        #expect(log.addNote("Order media", home: .chosen(cells.id)))
        #expect(texts(cells) == ["Order media"])
    }

    @Test func eachNoteIsCountedOnce() throws {
        let (_, note) = try session("Colonies")
        try write("Loose one")
        try write("Another")
        #expect(book.noteCounts == [cloning.id: 1, nil: 2])
        book.file(note: note, .chosen(cloning.id))
        #expect(texts(cloning) == ["Colonies"])
        #expect(book.noteCounts.values.reduce(0, +) == log.notes.count)
    }

    // MARK: Changing topics

    @Test func deletingATopicKeepsItsNotes() throws {
        let (_, inside) = try session("Colonies")
        let loose = try write("Order plates")
        book.file(note: loose, .chosen(cloning.id))
        book.remove(cloning.id)
        #expect(texts(nil) == ["Order plates", "Colonies"])
        #expect(log.notes.count == 2)

        try #require(book.offer).undo()
        #expect(texts(cloning) == ["Order plates", "Colonies"])
        // Only the one that was picked by hand is picked again.
        #expect(log.entry(inside)?.home == .asSession)
        #expect(log.entry(loose)?.home == .chosen(cloning.id))
    }

    @Test func mergingMovesNotesAndCanBeUndone() throws {
        _ = try session("Colonies")
        let (a, b) = (try write("Order plates"), try write("Order tips"))
        for note in [a, b] { book.file(note: note, .chosen(cloning.id)) }
        book.merge(cloning.id, into: cells.id)
        #expect(texts(cells) == ["Order tips", "Order plates", "Colonies"])
        // Moved since, so Undo leaves it alone.
        book.file(note: b, .chosen(nil))
        try #require(book.offer).undo()
        #expect(texts(cloning) == ["Order plates", "Colonies"])
        #expect(texts(nil) == ["Order tips"])
        #expect(texts(cells).isEmpty)
    }

    @Test func aDeletedNoteComesBackToItsTopic() throws {
        let (_, note) = try session("Colonies")
        book.file(note: note, .chosen(cells.id))
        log.remove(note)
        #expect(texts(cells).isEmpty)
        log.undoRemove()
        #expect(texts(cells) == ["Colonies"])
    }

    // MARK: Looking

    @Test func searchFindsANoteByItsTopic() throws {
        _ = try session("Colonies")
        let loose = try write("Order plates")
        book.file(note: loose, .chosen(cells.id))
        let finder = KeptFinder(
            stocks: [], places: LocationList([]), lexicon: try .bundled(), sessions: log.all, notes: log.notes, topics: book.list)
        func notes(_ typed: String) -> [String] { finder.search(typed).filter { $0.kind == .note }.map(\.name) }
        #expect(notes("clon") == ["Colonies"])
        #expect(notes("cells") == ["Order plates"])
        #expect(notes("cells order") == ["Order plates"])
    }

    @Test func aNoteHasOneKind() throws {
        func kind(_ tags: Set<Note.Tag>) -> NoteKind { NoteKind(LogEntry(.note(Note("a", tags: tags)), at: clock.now)) }
        #expect(kind([]) == .plain)
        #expect(kind([.voice]) == .plain)
        #expect(kind([.voice, .toDo]) == .toDo)
        #expect(kind([.dayEnd, .question]) == .question)
        #expect(kind([.dump]) == .dump)
        #expect(NoteKind(LogEntry(.reading(LoggedValue("a", .count(1))), at: clock.now)) == .calculation)
    }

    // MARK: Saved notes

    /// Goes through real databases, with a session and a note as they were saved before this.
    @Test func olderNotesStillOpenAndCanBeFiled() throws {
        let (sessions, notes) = (try ItemFile.sessions.container(inMemory: true), try ItemFile.notes.container(inMemory: true))
        let (session, loose) = (UUID(uuidString: "00000000-0000-0000-0000-000000000001"), UUID())
        let old = """
            {"id":"\(loose)","at":0,"content":{"note":{"_0":{"text":"Old one","tags":["question"]}}},"earlier":[]}
            """
        for (container, id, json) in [(sessions, try #require(session), SavedSessionTests.saved), (notes, loose, old)] {
            let context = ModelContext(container)
            context.insert(StoredItem(id: id, created: .now, data: Data(json.utf8)))
            try context.save()
        }
        func open() -> SessionLog {
            SessionLog(sessions: ItemStore<Session>(container: sessions), notes: ItemStore<LogEntry>(container: notes))
        }
        let log = open()
        #expect(log.unreadable == 0)
        #expect(log.entry(loose)?.note == Note("Old one", tags: [.question]))
        #expect(log.notes.count > 1)
        #expect(log.notes.allSatisfy { $0.home == .asSession })

        let book = TopicBook(keeper: ItemKeeper(store: FakeItemStore<Topic>()), log: log)
        book.put(cells)
        for note in log.notes { book.file(note: note.id, .chosen(cells.id)) }
        let again = open()
        #expect(again.unreadable == 0)
        #expect(again.notes.map(\.id) == log.notes.map(\.id))
        #expect(again.notes.allSatisfy { $0.home == .chosen(cells.id) })
    }
}
