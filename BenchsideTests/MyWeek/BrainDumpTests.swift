import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct BrainDumpTests {
    private let sessions = FakeItemStore<Session>()
    private let notes = FakeItemStore<LogEntry>()
    private let week: MyWeek

    init() throws {
        week = MyWeek(
            log: SessionLog(sessions: sessions, notes: notes, now: { ProtocolFixtures.start }), marks: FakeItemStore<NoteMark>(),
            meetings: FakeItemStore<LabMeeting>(), drafts: FakeItemStore<MethodsDraft>(), defaults: try #require(UserDefaults(suiteName: "dump.\(UUID())")),
            now: { ProtocolFixtures.start })
    }

    @Test func typedLinesAreKeptAsLines() {
        #expect(BrainDump.lines(" order tips. soon\n\nis 58 °C too hot?\n order tips. soon ") == ["order tips. soon", "is 58 °C too hot?"])
        #expect(BrainDump.lines("  \n ").isEmpty)
    }

    @Test func oneLongStretchIsTakenBySentence() {
        #expect(BrainDump.lines("Order tips. Add 0.5 mL next time. Is it the primer?")
            == ["Order tips.", "Add 0.5 mL next time.", "Is it the primer?"])
    }

    @Test func theExactWordsStayWhateverIsSorted() throws {
        let words = "order tips\nis it the primer?\ntry a longer run"
        let id = try #require(week.brainDump(words))
        week.sort("order tips", of: id, as: .toDo)
        week.sort("is it the primer?", of: id, as: .question)
        week.sort("try a longer run", of: id, as: .idea)
        #expect(week.openToDos.compactMap { $0.note?.text } == ["order tips"])
        #expect(week.openQuestions.map(\.words) == ["is it the primer?"])
        #expect(week.piece(of: id, line: "try a longer run")?.note?.tags == [.idea])
        week.log.remove(try #require(week.openToDos.first?.id))
        #expect(week.log.entry(id)?.note?.text == words)
        #expect(week.dumps.map(\.id) == [id])
        #expect(week.log.entry(id)?.earlier.isEmpty == true)
    }

    @Test func aLineChangesItsKindInsteadOfBeingFiledTwice() throws {
        let id = try #require(week.brainDump("order tips"))
        week.sort("order tips", of: id, as: .toDo)
        week.sort("order tips", of: id, as: .note)
        #expect(week.log.notes.count == 2)
        #expect(week.openToDos.isEmpty)
        week.sort("order tips", of: id, as: nil)
        #expect(week.log.notes.map(\.id) == [id])
        week.log.undoRemove()
        #expect(week.piece(of: id, line: "order tips") != nil)
    }

    /// Nothing is made out of a line nobody wrote.
    @Test func onlyLinesOfTheDumpCanBeSorted() throws {
        let id = try #require(week.brainDump("order tips"))
        week.sort("order 500 tips", of: id, as: .toDo)
        #expect(week.log.notes.count == 1)
        #expect(week.brainDump("  ") == nil)
    }

    /// In a session, the pieces go where the dump is.
    @Test func piecesStayWithTheSessionOfTheDump() throws {
        week.log.start()
        let id = try #require(week.brainDump("order tips"))
        let session = try #require(week.log.end())
        week.sort("order tips", of: id, as: .toDo)
        #expect(week.log[session.id]?.entries.count == 2)
    }

    @Test func aModelCanOnlyNameAKind() {
        #expect(OnDeviceWriter.kind(from: "To-do.") == .toDo)
        #expect(OnDeviceWriter.kind(from: " question\n") == .question)
        #expect(OnDeviceWriter.kind(from: "todo: order 500 tips") == nil)
        #expect(OnDeviceWriter.kind(from: "") == nil)
        for kind in LineKind.allCases { #expect(LineKind(Note("x", tags: kind.tags)) == kind) }
    }
}
