import Foundation
import Testing

@testable import Benchside

/// Suggesting one of the person's own topics from what a session says.
@MainActor @Suite struct TopicGuessTests {
    private struct Picker: TopicPicking {
        let answer: String?
        func pick(_ question: String) async -> String? { answer }
    }

    private let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>())
    private let book: TopicBook
    private let cloning = Topic(name: "Cloning")
    private let gels = Topic(name: "Gels")

    init() {
        book = TopicBook(keeper: ItemKeeper(store: FakeItemStore<Topic>()), log: log)
        book.put(cloning)
        book.put(gels)
    }

    private func session(_ notes: String..., tags: Set<Note.Tag> = []) throws -> Session {
        log.start()
        for note in notes { log.addNote(note, tags: tags) }
        return try #require(log.end())
    }

    @Test func aNameThatWasWrittenDownIsEnough() async throws {
        #expect(await book.guess(for: try session("Second try at cloning."), picker: nil) == .topic(cloning.id))
        // Only the whole word, and only if one topic fits.
        #expect(await book.guess(for: try session("Bought gelatin"), picker: nil) == nil)
        #expect(await book.guess(for: try session("Cloning, then gels"), picker: nil) == nil)
    }

    @Test func aSmallerTopicComesBeforeTheOneItIsIn() async throws {
        let ligation = Topic(name: "Ligation", inside: cloning.id)
        book.put(ligation)
        #expect(await book.guess(for: try session("Cloning day, set up the ligation"), picker: nil) == .topic(ligation.id))
    }

    /// The outline is by name, so Cloning is 1 and Gels is 2.
    @Test func theModelCanOnlyPickFromTheList() async throws {
        let session = try session("Bands ran crooked")
        #expect(await book.guess(for: session, picker: Picker(answer: " 2.\n")) == .topic(gels.id))
        for answer in ["0", "3", "-1", "Gels", "2 or 1", "", nil] {
            #expect(await book.guess(for: session, picker: Picker(answer: answer)) == nil, "\(answer ?? "nil")")
        }
        #expect(log[session.id]?.topic == nil, "a guess files nothing")
    }

    @Test func nothingIsSuggestedOverAChoiceOrFromABrainDump() async throws {
        let filed = try session("Bands ran crooked")
        book.file(filed.id, in: nil)
        let now = try #require(log[filed.id])
        #expect(await book.guess(for: now, picker: Picker(answer: "2")) == nil)
        #expect(await book.guess(for: try session("Tired of cloning", tags: [.dump]), picker: Picker(answer: "1")) == nil)
    }

    @Test func aHalfFullPlateIsALooseEnd() {
        var plate = PlateMap(shape: GridShape(rows: 2, columns: 2))
        #expect(!plate.isHalfFull, "nothing in it yet")
        plate.toggle(Well(row: 0, column: 0))
        #expect(plate.isHalfFull)
        for well in plate.plan.dropFirst() { plate.toggle(well) }
        #expect(!plate.isHalfFull, "full")
    }
}
