import Foundation
import Testing

@testable import Benchside

@Suite struct CatchUpTests {
    private typealias W = WeekFixtures

    /// A Friday evening, and a Monday morning less than 72 hours later.
    private func friday() throws -> Date { try W.day(2026, 1, 9).date(in: .gmt).addingTimeInterval(6 * 3600) }
    private func monday() throws -> Date { try W.day(2026, 1, 12).date(in: .gmt).addingTimeInterval(-3 * 3600) }

    private func catchUp(
        _ sessions: [Session] = [], notes: [LogEntry] = [], toDos: Int = 0, runs: [FollowedRun] = [], timers: TimerSet = TimerSet(),
        putAway: Date? = nil, now: Date
    ) -> CatchUp? {
        CatchUp(
            sessions: sessions, notes: notes, toDos: toDos, questions: 0, runs: runs, timers: timers, putAway: putAway, now: now,
            zone: .gmt)
    }

    @Test func itComesAfterAWeekendAndNotOvernight() throws {
        let session = try W.session([W.note("plates are in")], start: friday())
        #expect(catchUp([session], now: try monday())?.session?.id == session.id)
        #expect(catchUp([session], now: try friday().addingTimeInterval(14 * 3600)) == nil)
        #expect(catchUp(now: try monday()) == nil)
    }

    @Test func putAwayMeansGoneUntilTheNextBreak() throws {
        let session = try W.session([W.note("plates are in")], start: friday())
        let first = try #require(catchUp([session], now: monday()))
        #expect(catchUp([session], putAway: first.lastActivity, now: try monday()) == nil)
        let later = try W.session([W.note("back")], start: monday())
        #expect(catchUp([session, later], putAway: first.lastActivity, now: try monday().addingTimeInterval(5 * 86400))?.session?.id == later.id)
    }

    @Test func writingAnythingDownEndsIt() throws {
        let session = try W.session([W.note("plates are in")], start: friday())
        let note = LogEntry(W.note("back"), at: try monday())
        #expect(catchUp([session], notes: [note], now: try monday().addingTimeInterval(60)) == nil)
    }

    @Test func itListsWhatIsOpen() throws {
        var open = try ProtocolRun(of: ProtocolFixtures.saved(), at: friday())
        try open.next(at: friday())
        var closed = try ProtocolRun(of: ProtocolFixtures.saved(), at: friday())
        try closed.end(at: friday())
        let timers = TimerSet(runs: [
            try TimerRun(name: "plates", duration: TimeSpan(5 * 24, .hours), start: friday()),
            try TimerRun(name: "old", duration: TimeSpan(1, .minutes), start: friday()),
        ])
        let found = try #require(catchUp(toDos: 2, runs: [FollowedRun(run: open), FollowedRun(run: closed)], timers: timers, now: monday()))
        #expect(found.runs.map(\.id) == [open.id])
        // One that has rung is not still set.
        #expect(found.timers.count == 1)
        let lines = CatchUpText().lines(found)
        #expect(lines.count == 3)
        #expect(lines.contains { $0.contains("2 to-dos") })
        #expect(!lines.contains { $0.contains("week.") || $0.contains("%") })
    }
}
