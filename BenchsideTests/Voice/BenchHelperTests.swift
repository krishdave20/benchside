import Foundation
import Lexicon
import Testing

@testable import Benchside

/// From the words someone says to a timer that is really running.
@MainActor @Suite struct BenchHelperTests {
    private final class Clock { var now = TimerFixtures.start }
    private let clock = Clock()
    private let board: TimerBoard
    private let log: SessionLog
    private let flow: VoiceFlow
    private let listener = FakeListener()
    private let speaker = FakeSpeaker()

    init() throws {
        let clock = clock
        let board = TimerBoard(alerts: FakeAlerts(), store: FakeTimerStore(), now: { clock.now })
        let log = SessionLog(sessions: nil, notes: nil, now: { clock.now })
        let waits = FakeClock()
        self.board = board
        self.log = log
        flow = VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: listener, speaker: speaker,
            phrases: [], wait: { await waits.wait($0) })
        let helper = BenchHelper(board: board, log: log, now: { clock.now }, pickLine: { 1 })
        flow.carryOut = { helper.carryOut($0) }
        flow.takeBackLast = { helper.takeBack }
        flow.things = ThingDesk([helper])
    }

    private func type(_ text: String) async {
        flow.submit(typed: text)
        await settle()
    }

    private var reply: String? {
        // A number and its unit are joined by a space that never breaks across lines.
        if case .done(let reply) = flow.conversation.phase {
            reply.text.replacingOccurrences(of: "\u{00A0}", with: " ")
        } else {
            nil
        }
    }

    private var lengths: [Double?] { board.timers.runs.map { $0.program.stages[0].steps[0].duration?.value(in: .seconds) } }

    @Test(arguments: ["set a timer for five minutes", "start a 5 minute timer", "five minute timer"])
    func aTimerStartsAtOnce(phrase: String) async {
        await type(phrase)
        #expect(lengths == [300])
        #expect(reply?.contains("5 min") == true)
    }

    @Test func aTimerStartsByName() async {
        flow.setHandsFree(true)
        await until { flow.activity == .waiting && listener.isOpen }
        listener.hear("Hey Erlen set a timer for five minutes", isFinal: true)
        await until { !board.timers.runs.isEmpty }
        await until { flow.activity == .listening("") }
        #expect(lengths == [300])
        #expect(speaker.said.last?.contains("5 minutes") == true)
        flow.setHandsFree(false)
    }

    @Test func aTimerWithoutATimeIsAskedAbout() async {
        await type("start a timer for the gel")
        #expect(flow.conversation.phase == .askingTime(name: "gel", wasUnclear: false))
        await type("purple")
        #expect(flow.conversation.phase == .askingTime(name: "gel", wasUnclear: true))
        #expect(board.timers.runs.isEmpty)
        await type("thirty minutes")
        #expect(lengths == [1800])
        #expect(board.timers.runs.first?.name == "gel")
    }

    /// It says what it did, and that can be taken back.
    @Test func aLikelyTimerStartsAtOnce() async {
        await type("run the gel for 30 minutes")
        #expect(lengths == [1800])
        await type("yes")
        #expect(board.timers.runs.count == 1, "A yes to nothing starts nothing.")
        await type("run the gel for 30 minutes")
        await type("scratch that")
        #expect(board.timers.runs.count == 1)
    }

    @Test func aDoubtfulTimeStartsNothing() async {
        for phrase in ["set a timer for thirty to forty seconds", "start a timer for ten", "start two ten minute timers"] {
            await type(phrase)
            await type("yes")
            #expect(board.timers.runs.isEmpty, "\(phrase)")
        }
    }

    @Test func aCorrectionIsAboutTheTimerAndNotTheSum() async {
        await type("how much 100x amp for 10 mL")
        await type("yes")
        await type("run the gel for 30 minutes")
        await type("no, make that ten minutes")
        #expect(lengths == [600])
    }

    @Test func timeLeftPauseAndResume() async {
        await type("start a ten minute timer for the digest")
        clock.now += 360
        await type("how long is left on the digest")
        #expect(reply?.contains("4 min") == true)
        await type("stop the digest timer")
        #expect(board.timers.runs.first?.phase(at: clock.now) == .paused)
        clock.now += 60
        await type("resume")
        #expect(board.timers.runs.first?.phase(at: clock.now) == .running)
        #expect(reply?.contains("4 min") == true)
        clock.now += 240
        await type("how long is left on the digest")
        #expect(reply == Copy.text("said.finished", "Digest"))
    }

    @Test func withSeveralItAsksWhichAndStopsNone() async {
        await type("start a ten minute timer for the digest")
        await type("start a five minute timer for the gel")
        await type("cancel the timer")
        guard case .thing(.ask(let question)) = flow.conversation.phase else { return #expect(Bool(false), "did not ask") }
        #expect(question.choices.count == 2)
        #expect(board.timers.runs.allSatisfy { $0.phase(at: clock.now) == .running })
    }

    @Test func withoutTimersItSaysSo() async {
        await type("how long left")
        #expect(reply == Copy.text("said.none"))
    }

    /// Fifteen and fifty sound alike, and only one of them is what was said.
    @Test func aTimeThatCouldBeAnotherIsAskedAbout() async {
        flow.setHandsFree(true)
        await until { flow.activity == .waiting && listener.isOpen }
        listener.hear(
            "Hey Erlen set a timer for fifteen minutes", isFinal: true,
            guesses: ["Hey Erlen set a timer for fifteen minutes", "Hey Erlen set a timer for fifty minutes"])
        await until { if case .choosing = flow.conversation.phase { true } else { false } }
        guard case .choosing(let readings) = flow.conversation.phase else { return #expect(Bool(false), "did not ask") }
        #expect(readings.options.count == 2 && readings.options[0].contains("15"), "both are offered: \(readings.options)")
        #expect(board.timers.runs.isEmpty)
        flow.setHandsFree(false)
        flow.choose(0)
        await until { !board.timers.runs.isEmpty }
        #expect(lengths == [900])
    }

    @Test func rememberThisWaitsForTheNote() async {
        await type("remember this")
        #expect(flow.conversation.phase == .askingNote)
        #expect(log.notes.isEmpty)
        // It sounds like a request, and is still only a note.
        await type("start a five minute timer")
        #expect(board.timers.runs.isEmpty)
        #expect(log.notes.count == 1)
    }

    @Test func aNoteCanBeCalledOff() async {
        await type("remember this")
        await type("cancel")
        #expect(flow.conversation.phase == .notice(.dropped))
        #expect(log.notes.isEmpty)
    }

    @Test func aNoteIsKept() async {
        await type("note, colonies looked small")
        #expect(log.notes.count == 1)
        // This log has no file, so it must not claim the note was saved.
        #expect(reply == Copy.text("said.note.notSaved", "colonies looked small"))
    }
}
