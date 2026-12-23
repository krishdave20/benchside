import Foundation
import Lexicon
import Testing

@testable import Benchside

/// What is said right after something: a correction, "go on", "got it" and "say that again".
@MainActor @Suite struct AfterwardsTests {
    private let board: TimerBoard
    private let log: SessionLog
    private let flow: VoiceFlow
    private let speaker = FakeSpeaker()
    private let listener = FakeListener()

    init() throws {
        let board = TimerBoard(alerts: FakeAlerts(), store: FakeTimerStore(), now: { TimerFixtures.start })
        let log = SessionLog(sessions: nil, notes: nil, now: { TimerFixtures.start })
        let waits = FakeClock()
        self.board = board
        self.log = log
        flow = VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: listener, speaker: speaker,
            phrases: [], wait: { await waits.wait($0) })
        let helper = BenchHelper(board: board, log: log, now: { TimerFixtures.start }, pickLine: { 1 })
        flow.carryOut = { helper.carryOut($0) }
        flow.takeBackLast = { helper.takeBack }
    }

    private func type(_ text: String) async {
        flow.submit(typed: text)
        await settle()
    }

    private var minutes: [Double?] { board.timers.runs.map { $0.program.stages[0].steps[0].duration?.value(in: .minutes) } }
    private var notes: [String] { log.notes.compactMap { if case .note(let note) = $0.content { note.text } else { nil } } }

    @Test(arguments: ["no, fifteen", "no, fifteen minutes", "make that fifteen"])
    func aWrongTimerIsReplacedAfterAYes(correction: String) async {
        await type("start a fifty minute timer for the gel")
        await type(correction)
        #expect(minutes == [50], "nothing changes before the yes")
        await type("yes")
        #expect(minutes == [15])
        #expect(board.timers.runs.first?.name == "gel")
    }

    @Test func noLeavesTheFirstTimer() async {
        await type("set a timer for fifty minutes")
        await type("no, fifteen")
        await type("no")
        #expect(minutes == [50])
        await type("set a timer for two minutes")
        #expect(minutes.count == 2, "a new timer replaces nothing")
    }

    /// It used to change the calculation from before the timer.
    @Test func aCorrectionIsNeverAboutAnOlderCalculation() async {
        await type("how much 100x amp for 10 mL")
        await type("yes")
        await type("set a timer for fifty minutes")
        await type("no, fifteen")
        guard case .suggested(let suggestion) = flow.conversation.phase else { return #expect(Bool(false)) }
        #expect(suggestion.intent == .startNamedTimer(name: nil, duration: TimeSpan(15, .minutes)))
    }

    @Test func aNoteIsSaidAgainAndReplaced() async {
        await type("note lane three looks smeared")
        await type("no, make that lane four")
        #expect(flow.conversation.phase == .askingNote && notes == ["lane three looks smeared"])
        await type("lane four looks smeared")
        #expect(notes == ["lane four looks smeared"])
    }

    @Test func scratchThatTakesBackATimerAndANote() async {
        await type("set a timer for five minutes")
        await type("scratch that")
        #expect(board.timers.runs.isEmpty)
        await type("note the pellet was loose")
        await type("scratch that")
        #expect(notes.isEmpty)
    }

    @Test func gotItEndsItAndChangesNothing() async {
        await type("set a timer for five minutes")
        await type("got it")
        #expect(flow.conversation.phase == .idle && minutes == [5])
    }

    /// "Okay" could mean "I heard you", so it never counts as a yes.
    @Test func okayIsNotAYes() async {
        await type("set a timer for fifty minutes")
        await type("no, fifteen")
        await type("okay")
        #expect(minutes == [50])
        #expect(flow.conversation.isWaiting)
    }

    @Test func goOnSaysTheNextPart() {
        var reply = Conversation.Reply("One. Two. Three.", spoken: "One.")
        reply.rest = ["Two.", "Three."]
        var conversation = flow.conversation
        conversation.phase = .done(reply)
        for expected in ["Two.", "Three."] {
            _ = conversation.hear("go on")
            guard case .done(let now) = conversation.phase else { return #expect(Bool(false)) }
            #expect(now.spoken == expected && now.text == reply.text)
        }
        _ = conversation.hear("go on")
        #expect(conversation.phase == .ready(.command(.resume)))
    }

    @Test func aLongStepKeepsEveryWord() {
        let step = "Step 2 of 9. Wash. " + String(repeating: "Add 750 µL of PE. Spin for 1.5 min at 13,000 x g. ", count: 8)
        let parts = StepWords.parts(step)
        #expect(parts.count > 1 && parts.joined() == step)
        #expect(StepWords.parts("Spin for 1.5 min.") == ["Spin for 1.5 min."])
    }

    @Test func sayThatAgainRepeatsWhatNobodyAskedFor() async {
        await type("set a timer for five minutes")
        Task { await flow.speakUp("The gel is done.", begin: { true }, end: {}) }
        await until { speaker.said.contains("The gel is done.") }
        await type("say that again")
        guard case .done(let reply) = flow.conversation.phase else { return #expect(Bool(false)) }
        #expect(reply.text == "The gel is done.")
    }
}
