import Foundation
import SwiftData
import Testing

@testable import Benchside

@MainActor @Suite struct SessionLogTests {
    private typealias F = TimerFixtures
    private final class Clock { var now = TimerFixtures.start }

    private let clock = Clock()
    private let sessions = FakeItemStore<Session>()
    private let notes = FakeItemStore<LogEntry>()

    private func log() -> SessionLog {
        let clock = clock
        return SessionLog(sessions: sessions, notes: notes, now: { clock.now })
    }

    @Test func everyEntryIsSavedAtOnce() throws {
        let log = log()
        log.start()
        #expect(sessions.saved.count == 1)
        #expect(log.add(.reading(LoggedValue("annealing temperature", .temperature(Temperature(58, .celsius))))))
        #expect(sessions.saved.first?.entries.first?.values.first?.label == "annealing temperature")
        #expect(!log.isNotSaved)
    }

    /// Goes through a real database, and drops everything that was in memory.
    @Test func aSessionIsStillRunningAfterTheAppIsKilled() throws {
        let files = (try ItemFile.sessions.container(inMemory: true), try ItemFile.notes.container(inMemory: true))
        func open() -> SessionLog {
            SessionLog(sessions: ItemStore<Session>(container: files.0), notes: ItemStore<LogEntry>(container: files.1), now: { F.start })
        }
        let first = open()
        first.start()
        first.addNote("lane 3 is the ladder")
        let second = open()
        #expect(second.current == first.current)
        #expect(second.current?.entries.count == 1)
        second.start()
        #expect(second.current?.id == first.current?.id)
        second.end()
        let third = open()
        #expect(!third.isInSession)
        #expect(third.past.count == 1)
    }

    @Test func outsideASessionOnlyNotesAreKept() {
        let log = log()
        #expect(!log.add(.reading(LoggedValue("cycles", .count(35)))))
        #expect(log.addNote("  order tips "))
        #expect(!log.addNote("  "))
        #expect(sessions.saved.isEmpty)
        #expect(notes.saved.map(\.content) == [.note(Note("order tips"))])
    }

    @Test func notesFromEverywhereAreListedNewestFirst() {
        let log = log()
        log.addNote("one")
        clock.now = F.at(10)
        log.start()
        log.addNote("two")
        log.add(.reading(LoggedValue("cycles", .count(35))))
        clock.now = F.at(20)
        log.end()
        log.addNote("three")
        #expect(log.notes.map(\.content) == [.note(Note("three")), .note(Note("two")), .note(Note("one"))])
    }

    @Test func aForgottenSessionAsksAndCanEndWhenItWentQuiet() {
        let log = log()
        log.start()
        clock.now = F.at(100)
        log.addNote("last thing")
        clock.now = F.at(100 + Session.quietLimit)
        #expect(log.looksForgotten(TimerSet()))
        #expect(log.isInSession)
        #expect(log.end(at: log.current?.lastActivity)?.endedAt == F.at(100))
        #expect(log.end() == nil)
    }

    @Test func aFileThatCannotBeWrittenIsReported() {
        let log = log()
        log.start()
        sessions.isBroken = true
        #expect(log.addNote("a"))
        #expect(log.isNotSaved)
        #expect(log.current?.entries.count == 1)
        sessions.isBroken = false
        log.addNote("b")
        #expect(!log.isNotSaved)
        #expect(sessions.saved.first?.entries.count == 2)
    }

    @Test func aTimerThatRanOutWhileTheAppWasClosedIsWrittenDown() throws {
        let log = log()
        log.start()
        let timers = TimerSet(runs: [try F.single(60)])
        log.follow(timers, from: TimerSet())
        clock.now = F.at(4000)
        log.follow(timers)
        log.follow(timers)
        let finishes = log.current?.entries.filter { if case .timer(let event) = $0.content { event.kind == .finished } else { false } }
        #expect(finishes?.count == 1)
        #expect(abs((finishes?.first?.at ?? .distantPast).timeIntervalSince(F.at(60))) < 0.01)
    }
}
