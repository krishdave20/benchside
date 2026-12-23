import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct TallyTests {
    private func tally(_ taps: Int) -> Tally {
        var tally = Tally()
        for _ in 0..<taps { tally.add() }
        return tally
    }

    @Test func undoGoesBackOneAndNeverBelowNothing() {
        var count = tally(3)
        count.undo()
        #expect(count.count == 2)
        for _ in 0..<5 { count.undo() }
        #expect(count.count == 0)
    }

    @Test func theBuzzComesOnEveryTen() {
        #expect((0..<35).filter { Tally.isTen(from: $0, to: $0 + 1) } == [9, 19, 29])
        // Undo from 11 to 10 is no new ten, and neither is starting again.
        #expect(!Tally.isTen(from: 11, to: 10))
        #expect(!Tally.isTen(from: 12, to: 0))
    }

    @Test func onlyAFinishedCountIsAnAnswer() throws {
        var count = tally(42)
        #expect(count.record == nil)
        count.name = "Plate 3"
        count.finish()
        let record = try #require(count.record)
        #expect(record.results.first?.value == .count(42))
        #expect(record.inputs.first?.value == .text("Plate 3"))
        // A tap that comes late does not change what was finished.
        count.add()
        #expect(count.count == 42)
        count.goOn()
        count.add()
        #expect(count.count == 43 && count.record == nil)
    }

    @Test func nothingCountedIsNothingFinished() {
        var count = Tally()
        count.finish()
        #expect(!count.isFinished && count.record == nil)
    }

    @Test func theCountIsKeptWhenTheAppCloses() {
        let count = tally(17)
        #expect(Tally(saved: count.saved) == count)
        #expect(Tally(saved: nil) == Tally())
        #expect(Tally(saved: Data("no".utf8)) == Tally())
    }

    @Test func aFinishedCountIsWrittenDownOnce() throws {
        let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { TimerFixtures.start })
        log.start()
        var count = tally(5)
        count.finish()
        let answer = LoggedCalculation(try #require(count.record))
        count.kept.finish(answer, in: log)
        count.kept.finish(answer, in: log)
        #expect(log.current?.entries.count == 1)
    }
}
