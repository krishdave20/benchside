import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Questions for the PI and brain dumps, from the words to the notebook.
@MainActor @Suite struct JotTalkTests {
    private final class Week: WeekTalking {
        let log: SessionLog
        init(_ log: SessionLog) { self.log = log }
        var mentorName: String { "my PI" }
        func addQuestion(_ words: String) -> LogEntry.ID? { log.writeNote(words, tags: [.question]) }
        func brainDump(_ words: String) -> LogEntry.ID? { log.writeNote(words, tags: [.dump]) }
        func openQuestionsWordForWord() -> [String] {
            log.notes.reversed().compactMap(\.note).filter { $0.tags.contains(.question) }.map(\.text)
        }
    }

    private final class Clock { var now = TimerFixtures.start }
    private let board: TimerBoard
    private let log: SessionLog
    private let flow: VoiceFlow
    private let listener = FakeListener()

    init() throws {
        let clock = Clock()
        let board = TimerBoard(alerts: FakeAlerts(), store: FakeTimerStore(), now: { TimerFixtures.start })
        // Each note a second later, so that they keep their order.
        let log = SessionLog(sessions: nil, notes: nil, now: {
            clock.now += 1
            return clock.now
        })
        let waits = FakeClock()
        self.board = board
        self.log = log
        flow = VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: listener, speaker: FakeSpeaker(),
            phrases: [], wait: { await waits.wait($0) })
        let helper = BenchHelper(board: board, log: log, week: Week(log), now: { TimerFixtures.start })
        flow.carryOut = { helper.carryOut($0) }
        flow.takeBackLast = { helper.takeBack }
    }

    private func type(_ text: String) async {
        flow.submit(typed: text)
        await settle()
    }

    private func notes(_ tag: Note.Tag) -> [String] { log.notes.compactMap(\.note).filter { $0.tags.contains(tag) }.map(\.text) }
    private var reply: Conversation.Reply? { if case .done(let reply) = flow.conversation.phase { reply } else { nil } }

    @Test func aQuestionIsKeptWordForWordAndNeverActedOn() async {
        await type("ask my PI if 30 minutes is enough")
        #expect(notes(.question) == ["if 30 minutes is enough"])
        #expect(board.timers.runs.isEmpty)
        #expect(reply?.text.hasPrefix("Saved for my PI: \"if 30 minutes is enough\".") == true)
        await type("scratch that")
        #expect(notes(.question).isEmpty)
    }

    @Test func aQuestionWithoutWordsIsAskedFor() async {
        await type("I have a question for my PI")
        #expect(flow.conversation.phase == .askingNote && flow.conversation.jot == .question)
        await type("start a ten minute timer or not?")
        #expect(notes(.question) == ["start a ten minute timer or not?"] && board.timers.runs.isEmpty)
        #expect(flow.conversation.jot == nil)
    }

    @Test func droppingAQuestionLeavesTheNextNoteAlone() async {
        await type("question for my PI")
        await type("never mind")
        await type("remember this")
        await type("the pellet was loose")
        #expect(notes(.question).isEmpty && log.notes.compactMap(\.note?.text) == ["the pellet was loose"])
    }

    @Test func openQuestionsAreReadAFewAtATime() async {
        await type("what do I need to ask my PI?")
        #expect(reply?.text == "No open questions for my PI.")
        for word in ["one", "two", "three", "four"] { await type("ask my PI about gel \(word)") }
        await type("what do I need to ask my PI?")
        #expect(reply?.text.contains("4 questions") == true && reply?.text.contains("about gel four") == true)
        #expect(reply?.spoken.contains("about gel three") == true && reply?.spoken.contains("about gel four") == false)
        await type("go on")
        #expect(reply?.spoken == "4. about gel four")
    }

    @Test func aBrainDumpIsOneNote() async {
        await type("brain dump")
        #expect(flow.conversation.jot == .dump)
        await type("order tips, set a timer for ten minutes, ask my PI about the gel")
        #expect(notes(.dump) == ["order tips, set a timer for ten minutes, ask my PI about the gel"])
        #expect(notes(.question).isEmpty && board.timers.runs.isEmpty)
    }
}
