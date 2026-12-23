import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct RemovingTests {
    private typealias F = TimerFixtures
    private final class Clock { var now = TimerFixtures.start }

    private let clock = Clock()
    private let sessions = FakeItemStore<Session>()
    private let notes = FakeItemStore<LogEntry>()

    private func log() -> SessionLog {
        let clock = clock
        return SessionLog(sessions: sessions, notes: notes, now: { clock.now })
    }

    private func kinds(_ session: Session?) -> [TimerEvent.Kind] {
        session?.entries.compactMap { if case .timer(let event) = $0.content { event.kind } else { nil } } ?? []
    }

    @Test func anEntryGoesFromTheFileAtOnceAndUndoPutsItBackInPlace() throws {
        let log = log()
        log.start()
        for (second, text) in [(1.0, "one"), (2, "two"), (3, "three")] {
            clock.now = F.at(second)
            log.addNote(text)
        }
        let before = try #require(log.current)
        #expect(log.remove(before.entries[1].id))
        #expect(sessions.saved.first?.entries.map(\.id) == [before.entries[0].id, before.entries[2].id])
        log.undoRemove()
        #expect(log.current?.entries == before.entries)
        #expect(sessions.saved.first?.entries == before.entries)
        #expect(log.removed == nil)
        log.undoRemove()
        #expect(log.current?.entries == before.entries)
    }

    @Test func undoKeepsWhatWasAddedSince() throws {
        let log = log()
        log.start()
        log.addNote("one")
        let id = try #require(log.current?.entries.first?.id)
        log.remove(id)
        clock.now = F.at(5)
        log.addNote("two")
        log.undoRemove()
        #expect(log.current?.entries.compactMap { $0.note?.text } == ["one", "two"])
    }

    @Test func aNoteOutsideASessionCanGoAndComeBack() throws {
        let log = log()
        log.addNote("order tips")
        let id = try #require(log.notes.first?.id)
        log.remove(id)
        #expect(notes.saved.isEmpty)
        log.undoRemove()
        #expect(notes.saved.map(\.id) == [id])
    }

    @Test func aRelaunchMakesItFinal() throws {
        let first = log()
        first.start()
        first.addNote("gone")
        first.remove(try #require(first.current?.entries.first?.id))
        let second = log()
        #expect(second.current?.entries.isEmpty == true)
        #expect(second.removed == nil)
        second.undoRemove()
        #expect(second.current?.entries.isEmpty == true)
    }

    @Test func theRunningSessionCanGo() throws {
        let log = log()
        log.start()
        log.addNote("a")
        let session = try #require(log.current)
        log.removeSession(session.id)
        #expect(!log.isInSession)
        #expect(sessions.saved.isEmpty)
        log.undoRemove()
        #expect(log.current == session)
    }

    /// Two running sessions would leave one that no screen shows.
    @Test func startingAnotherSessionEndsTheChanceToUndo() throws {
        let log = log()
        log.start()
        log.removeSession(try #require(log.current?.id))
        log.start()
        log.undoRemove()
        #expect(sessions.saved.count == 1)
    }

    @Test func onlyTheNewestDeletionIsForgottenByItsOwnTimer() throws {
        let log = log()
        log.addNote("one")
        log.addNote("two")
        log.remove(log.notes[0].id)
        let first = try #require(log.removed?.id)
        log.remove(log.notes[0].id)
        log.forgetRemoved(first)
        #expect(log.removed != nil)
        log.forgetRemoved(try #require(log.removed?.id))
        #expect(log.removed == nil)
    }

    // MARK: Timers

    @Test func aDeletedTimerEntryIsNotWrittenAgain() throws {
        let log = log()
        log.start()
        let timers = TimerSet(runs: [try F.single(60)])
        log.follow(timers, from: TimerSet())
        clock.now = F.at(100)
        log.follow(timers)
        #expect(kinds(log.current).contains(.finished))
        log.remove(try #require(log.current?.entries.last?.id))
        log.follow(timers)
        // Also not when it comes off the board, or after a relaunch.
        log.follow(TimerSet(), from: timers)
        let second = self.log()
        second.follow(timers)
        #expect(!kinds(second.current).contains(.finished))
        #expect(second.current?.entries.count == 1)
    }

    @Test func deletingTheStartLeavesTheEndOut() throws {
        let log = log()
        log.start()
        let timers = TimerSet(runs: [try F.single(60)])
        log.follow(timers, from: TimerSet())
        log.remove(try #require(log.current?.entries.first?.id))
        clock.now = F.at(100)
        log.follow(timers)
        #expect(log.current?.entries.isEmpty == true)
    }

    @Test func undoFollowsTheTimerAgain() throws {
        let log = log()
        log.start()
        let timers = TimerSet(runs: [try F.single(60)])
        log.follow(timers, from: TimerSet())
        log.remove(try #require(log.current?.entries.first?.id))
        log.undoRemove()
        clock.now = F.at(100)
        log.follow(timers)
        #expect(kinds(log.current).contains(.finished))
    }

    /// The end was deleted for good, so putting back the start must not bring it back.
    @Test func undoOfOneTimerEntryLeavesTheOtherDeleted() throws {
        let log = log()
        log.start()
        let timers = TimerSet(runs: [try F.single(60)])
        log.follow(timers, from: TimerSet())
        clock.now = F.at(100)
        log.follow(timers)
        log.remove(try #require(log.current?.entries.last?.id))
        log.remove(try #require(log.current?.entries.first?.id))
        log.undoRemove()
        log.follow(timers)
        #expect(log.current?.entries.count == 1)
        #expect(!kinds(log.current).contains(.finished))
    }

    // MARK: Changing

    @Test func aNoteCanBeChangedAnywhere() throws {
        let log = log()
        log.addNote("anneal at 85")
        log.start()
        log.addNote("lane 3")
        for note in log.notes { #expect(log.editNote(note.id, text: " fixed ", tags: [.question])) }
        #expect(log.notes.map(\.content) == Array(repeating: .note(Note("fixed", tags: [.question])), count: 2))
        #expect(Set(log.notes.compactMap { $0.earlier.first?.content }) == [.note(Note("anneal at 85")), .note(Note("lane 3"))])
        #expect(!log.editNote(log.notes[0].id, text: "  ", tags: []))
    }

    @Test func onlyNotesCanBeEdited() throws {
        let log = log()
        log.start()
        log.add(.reading(LoggedValue("cycles", .count(35))))
        #expect(!log.editNote(try #require(log.current?.entries.first?.id), text: "a", tags: []))
    }

    @Test func aSessionCanHaveATitle() throws {
        let log = log()
        log.start()
        let id = try #require(log.current?.id)
        log.renameSession(id, to: "  Cloning day ")
        #expect(sessions.saved.first?.title == "Cloning day")
        log.renameSession(id, to: " ")
        #expect(sessions.saved.first?.title == nil)
    }

    /// Sessions already on phones have no title and no list of forgotten timers.
    @Test func aSessionSavedBeforeThisCanBeRead() throws {
        let session = Session(startedAt: F.start)
        var saved = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(session)) as? [String: Any])
        saved["title"] = nil
        saved["forgottenTimers"] = nil
        let read = try JSONDecoder().decode(Session.self, from: JSONSerialization.data(withJSONObject: saved))
        #expect(read == session)
    }
}
