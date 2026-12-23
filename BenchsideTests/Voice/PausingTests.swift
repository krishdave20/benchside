import Foundation
import Lexicon
import Testing

@testable import Benchside

/// "Pause the timer", from the words to the timer.
@MainActor @Suite struct PausingTests {
    private final class Clock { var now = TimerFixtures.start }
    private let clock = Clock()
    private let board: TimerBoard
    private let flow: VoiceFlow

    init() throws {
        let clock = clock
        board = TimerBoard(alerts: FakeAlerts(), store: FakeTimerStore(), now: { clock.now })
        let waits = FakeClock()
        flow = VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: FakeListener(), speaker: FakeSpeaker(),
            phrases: [], wait: { await waits.wait($0) })
        let helper = BenchHelper(board: board, log: SessionLog(sessions: nil, notes: nil), now: { clock.now }, pickLine: { 1 })
        flow.carryOut = { helper.carryOut($0) }
        flow.things = ThingDesk([helper])
    }

    private func type(_ text: String) async {
        flow.submit(typed: text)
        await settle()
    }

    private func start(_ timers: (String?, Double)...) throws {
        for (name, minutes) in timers { _ = try board.start(name: name, duration: TimeSpan(minutes, .minutes)) }
    }

    private var paused: [String?] { board.timers.runs.filter { $0.phase(at: clock.now) == .paused }.map(\.name) }
    private var choices: [String] {
        if case .thing(.ask(let question)) = flow.conversation.phase { question.choices.map(\.label) } else { [] }
    }
    private var reply: String? { if case .done(let reply) = flow.conversation.phase { reply.text } else { nil } }

    @Test(arguments: ["pause the timer", "pause", "stop the timer", "pause the gel", "pause the gel timer"])
    func theOnlyTimerIsPausedAndGoesOn(phrase: String) async throws {
        try start(("gel", 30))
        await type(phrase)
        #expect(paused == ["gel"] && reply?.contains(Copy.text("said.resume")) == true)
        clock.now += 600
        await type("resume the timer")
        #expect(paused.isEmpty && reply?.contains("30") == true, "the pause cost no time")
    }

    @Test func runningTimersAreListenedForByName() throws {
        try start(("western", 60), (nil, 5))
        #expect(flow.things?.names == ["western"])
    }

    @Test func aNamePicksOneOfSeveral() async throws {
        try start(("gel", 30), ("western", 60))
        await type("pause the western")
        #expect(paused == ["western"])
        await type("pause the timer")
        #expect(paused == ["gel", "western"], "only one was still running")
        await type("resume the gel timer")
        #expect(paused == ["western"])
    }

    @Test(arguments: ["the western", "the second one", "western"])
    func withoutANameItAsksWhich(answer: String) async throws {
        try start(("gel", 30), ("western", 60))
        await type("pause the timer")
        #expect(paused.isEmpty && choices.count == 2 && choices.last?.contains("Western") == true)
        await type(answer)
        #expect(paused == ["western"])
    }

    @Test func aNameThatFitsNoneIsNeverGuessed() async throws {
        try start(("western", 60))
        await type("pause the weston")
        #expect(paused.isEmpty)
        await type("yes")
        #expect(paused == ["western"])
        await type("resume the western")
        try start(("gel", 30))
        await type("pause the weston")
        #expect(paused.isEmpty && choices.count == 2)
        await type("never mind")
        #expect(paused.isEmpty)
    }

    @Test func scratchThatTakesItBack() async throws {
        try start(("gel", 30))
        await type("pause the timer")
        await type("scratch that")
        #expect(paused.isEmpty)
    }

    @Test func itSaysWhenThereIsNothingToDo() async throws {
        await type("pause the timer")
        #expect(reply == Copy.text("said.none"))
        try start(("gel", 30))
        await type("resume the timer")
        #expect(reply == Copy.text("said.nonePaused"))
        await type("pause the gel")
        await type("pause the timer")
        #expect(reply == Copy.text("said.allPaused"))
        await type("pause the gel")
        #expect(paused == ["gel"] && reply?.contains("Gel") == true)
    }
}
