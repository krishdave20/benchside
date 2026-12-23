import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct GlovePadTests {
    private let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { TimerFixtures.start })

    @Test func closingPutsTheWordsInTheSession() {
        log.start()
        var draft = "Tube 4 is cloudy"
        let isTaken = log.takeDraft(&draft)
        #expect(isTaken && draft.isEmpty)
        #expect(log.current?.entries.compactMap(\.note?.text) == ["Tube 4 is cloudy"])
        // Closing an empty pad afterwards adds nothing.
        let isTakenAgain = log.takeDraft(&draft)
        #expect(!isTakenAgain)
        #expect(log.notes.count == 1)
    }

    @Test func aSessionThatEndedMeanwhileLosesNothing() {
        log.start()
        log.end()
        var draft = "Forgot the label"
        let isTaken = log.takeDraft(&draft)
        #expect(isTaken)
        #expect(log.notes.first?.note?.text == "Forgot the label")
    }

    @Test func aBlankPadIsNoNote() {
        log.start()
        var draft = " \n"
        let isTaken = log.takeDraft(&draft)
        #expect(!isTaken)
        #expect(log.notes.isEmpty)
    }
}
