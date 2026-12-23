import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Following a protocol by voice, from the words to the run that is saved.
@MainActor @Suite struct StepTalkTests {
    private final class Clock {
        var now = ProtocolFixtures.start
        var startsTimers = false
    }
    private let clock = Clock()
    private let library = ItemKeeper<SavedProtocol>(store: FakeItemStore<SavedProtocol>())
    private let log: SessionLog
    private let board: TimerBoard
    private let desk: ProtocolDesk
    private let guide: StepGuide
    private let flow: VoiceFlow
    private let listener = FakeListener()
    private let speaker = FakeSpeaker()
    private let miniprep: SavedProtocol

    init() throws {
        let clock = clock
        log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { clock.now })
        board = TimerBoard(alerts: FakeAlerts(), store: FakeTimerStore(), now: { clock.now })
        var content = ProtocolFixtures.content(["Step A", "Step B", "Step C"])
        content.name = "Miniprep"
        content.steps[1].timer = ProtocolFixtures.minutes(5)
        content.steps[1].notes = "Add 350 µL of N3. Mix 6 times."
        miniprep = try #require(library[try library.add(content)])
        desk = ProtocolDesk(runs: FakeItemStore<FollowedRun>(), library: library, timers: board, log: log, now: { clock.now },
            startsTimers: { clock.startsTimers })
        guide = StepGuide(desk: desk, library: library, board: board, now: { clock.now })
        let waits = FakeClock()
        flow = VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: listener, speaker: speaker, phrases: [],
            wait: { await waits.wait($0) })
        flow.guide = guide
        flow.things = ThingDesk([guide])
        let helper = BenchHelper(board: board, log: log, now: { clock.now }, pickLine: { 1 })
        flow.carryOut = { helper.carryOut($0) }
    }

    private func type(_ text: String) async {
        flow.submit(typed: text)
        await settle()
    }

    /// Starts the run and puts it on screen, as the app would.
    private func follow() throws -> UUID {
        let id = try desk.start(miniprep)
        guide.appear(id)
        return id
    }

    private func add(_ name: String) throws -> SavedProtocol {
        var content = ProtocolFixtures.content()
        content.name = name
        return try #require(library[try library.add(content)])
    }

    private func step(_ id: UUID) -> String? { desk[id]?.run.current?.step.name }
    private func isDone(_ id: UUID, _ index: Int) -> Bool { desk[id]?.run.steps[index].isSettled == true }

    private var reply: String? {
        if case .done(let reply) = flow.conversation.phase { reply.text.replacingOccurrences(of: "\u{00A0}", with: " ") } else { nil }
    }

    private func isAsked(_ command: RunCommand) -> Bool {
        if case .suggested(let suggestion) = flow.conversation.phase { suggestion.intent == .command(command) } else { false }
    }

    /// The step in front is listened for by name, and no longer once it is off the screen.
    @Test func theShownStepIsListenedFor() throws {
        #expect(guide.names == ["Miniprep"])
        let id = try follow()
        #expect(guide.names == ["Miniprep", "Step A"])
        guide.disappear(id)
        #expect(guide.names == ["Miniprep"])
    }

    // MARK: Moving

    @Test func nextMarksOneStepAndNamesTheNewOne() async throws {
        let id = try follow()
        await type("next step")
        #expect(step(id) == "Step B" && isDone(id, 0) && !isDone(id, 1))
        #expect(reply == "Step 2 of 3. Step B. 5 min. Want the timer?")
        #expect(board.timers.runs.isEmpty)
    }

    @Test func undoOpensTheStepAgain() async throws {
        let id = try follow()
        await type("next")
        await type("undo")
        #expect(step(id) == "Step A" && !isDone(id, 0))
    }

    @Test func goBackIDidntDoThat() async throws {
        let id = try follow()
        await type("next")
        await type("go back, I didn't do that")
        #expect(step(id) == "Step A" && !isDone(id, 0))
    }

    @Test func goBackOnlyLooks() async throws {
        let id = try follow()
        await type("next")
        await type("go back")
        #expect(step(id) == "Step A" && isDone(id, 0))
        // Moving on again marks nothing, and undoing that only goes back.
        await type("next")
        #expect(step(id) == "Step B" && !isDone(id, 1))
        await type("undo")
        #expect(step(id) == "Step A" && isDone(id, 0))
        await type("go back")
        #expect(reply == Copy.text("steps.first"))
    }

    /// "Next next" may be one step and its echo.
    @Test func anEchoIsAsked() async throws {
        let id = try follow()
        await type("next next")
        #expect(isAsked(.next) && step(id) == "Step A")
        await type("no")
        #expect(step(id) == "Step A")
        await type("next next")
        await type("yes")
        #expect(step(id) == "Step B")
    }

    @Test func aDoubtfulHearingIsAsked() throws {
        let id = try follow()
        _ = flow.conversation.hear("next")
        flow.conversation.doubt()
        flow.doWhatWasAsked()
        #expect(isAsked(.next) && step(id) == "Step A")
    }

    @Test func undoNeverReachesPastATap() async throws {
        let id = try follow()
        await type("next")
        try desk.next(id)
        await type("undo")
        #expect(isDone(id, 0) && isDone(id, 1) && step(id) == "Step C")
    }

    @Test func undoAfterATapAsks() async throws {
        let id = try follow()
        try desk.next(id)
        await type("undo")
        #expect(isAsked(.reopen) && isDone(id, 0))
        await type("yes")
        #expect(!isDone(id, 0))
    }

    @Test func doingAStepAgainNeedsAYes() async throws {
        let id = try follow()
        await type("redo this step")
        #expect(isAsked(.redo) && desk[id]?.run.steps.count == 3)
        await type("yes")
        #expect(desk[id]?.run.steps.count == 4)
    }

    @Test func skippingIsRecordedAsSkipped() async throws {
        let id = try follow()
        await type("skip")
        #expect(desk[id]?.run.tally.skipped == 1 && step(id) == "Step B")
    }

    @Test func theEndIsSaidAndFinishingNeedsAYes() async throws {
        let id = try follow()
        for _ in 1...3 { await type("next") }
        #expect(reply == Copy.text("steps.end"))
        await type("next")
        #expect(desk[id]?.run.isEnded == false)
        await type("finish the protocol")
        #expect(desk[id]?.run.isEnded == false)
        await type("yes")
        #expect(desk[id]?.run.isEnded == true)
    }

    // MARK: Asking

    @Test func readsTheStepAsItWasSaved() async throws {
        _ = try follow()
        await type("next")
        await type("read me the step")
        #expect(reply == "Step 2 of 3. Step B. 5 min. Add 350 µL of N3. Mix 6 times.")
        await type("how long is this step?")
        #expect(reply == "5 min.")
        await type("what's next")
        #expect(reply == "Next: Step C.")
        await type("where was I")
        #expect(reply == "Step 2 of 3. Step B. 5 min.")
    }

    // MARK: The timer

    @Test func yesTakesUpTheOfferedTimer() async throws {
        let id = try follow()
        await type("next")
        await type("yes")
        #expect(board.timers.runs.map(\.name) == ["Step B"])
        #expect(desk[id]?.timers.count == 1)
        await type("start the timer")
        #expect(board.timers.runs.count == 1)
        #expect(reply == Copy.text("steps.timer.already"))
    }

    /// Someone can choose that timers start with their step. Then there is nothing to offer.
    @Test func aTimerThatStartedWithItsStepIsNotOffered() async throws {
        clock.startsTimers = true
        _ = try follow()
        await type("next")
        #expect(board.timers.runs.count == 1)
        #expect(reply == "Step 2 of 3. Step B. 5 min. Its timer is running.")
        await type("yes")
        #expect(board.timers.runs.count == 1)
    }

    @Test func otherTalkEndsTheOffer() async throws {
        _ = try follow()
        await type("next")
        await type("did you see the game")
        #expect(flow.conversation.phase == .idle)
        await type("yes")
        #expect(board.timers.runs.isEmpty)
    }

    @Test func aFinishedTimerMovesNothing() async throws {
        let id = try follow()
        await type("next")
        await type("yes")
        clock.now += 600
        board.refresh()
        #expect(step(id) == "Step B" && !isDone(id, 1))
    }

    @Test func aTimerForAStepWithoutATimeIsAskedAbout() async throws {
        _ = try follow()
        await type("start the timer")
        #expect(flow.conversation.phase == .askingTime(name: nil, wasUnclear: false))
        await type("two minutes")
        #expect(board.timers.runs.count == 1)
    }

    // MARK: Notes

    @Test func whatWentWrongStaysWithTheStep() async throws {
        let id = try follow()
        await type("something went wrong")
        #expect(flow.conversation.phase == .askingNote)
        await type("Half of it spilled")
        await type("something went wrong, the lid was open")
        let step = try #require(desk[id]?.run.current)
        #expect(desk[id]?.run.notes(on: step.id) == ["Half of it spilled", "something went wrong, the lid was open"])
    }

    // MARK: Starting

    @Test func startingWaitsForAYesAndOpensTheScreen() async throws {
        await type("start my miniprep")
        #expect(desk.underWay.isEmpty)
        await type("yes")
        #expect(desk.underWay.count == 1 && guide.opening == desk.underWay.first?.id)
    }

    @Test func startingAgainGoesBackToTheSameRun() async throws {
        let id = try desk.start(miniprep)
        try desk.next(id)
        await type("start my miniprep")
        #expect(desk.underWay.map(\.id) == [id] && guide.opening == id)
        #expect(reply?.contains("Step 2 of 3") == true)
    }

    @Test func twoThatFitAreAQuestion() async throws {
        let midi = try add("Plasmid midi")
        _ = try add("Plasmid maxi")
        await type("start my plasmid protocol")
        guard case .thing(.ask(let question)) = flow.conversation.phase else { Issue.record("\(flow.conversation.phase)"); return }
        #expect(question.choices.count == 2)
        await type("midi")
        await type("yes")
        #expect(desk.underWay.map(\.run.protocolID) == [midi.id])
    }

    @Test func anUnknownNameStartsNothing() async {
        await type("start my western blot")
        #expect(reply == Copy.text("steps.unknown", "western blot"))
        #expect(desk.underWay.isEmpty)
    }

    // MARK: Which run

    @Test func theOneOnScreenIsMeant() async throws {
        let other = try desk.start(try add("Gel"))
        let id = try follow()
        await type("next")
        #expect(step(id) == "Step B" && step(other) == "Step A")
    }

    /// With nothing on screen, "next" shows the place first and marks nothing.
    @Test func nothingIsMarkedOutOfSight() async throws {
        let id = try desk.start(miniprep)
        await type("next")
        #expect(step(id) == "Step A" && !isDone(id, 0) && guide.opening == id)
        guide.opening = nil
        let other = try desk.start(try add("Gel"))
        await type("next")
        guard case .thing(.ask(let question)) = flow.conversation.phase else { Issue.record("\(flow.conversation.phase)"); return }
        #expect(Set(question.choices.map(\.id)) == [id, other])
    }

    @Test func withoutAProtocolItSaysSo() async {
        await type("next")
        #expect(reply == Copy.text("steps.none"))
    }

    // MARK: Hands-free

    @Test func worksByNameAcrossTheBench() async throws {
        let id = try follow()
        flow.setHandsFree(true)
        await until { flow.activity == .waiting && listener.isOpen }
        // Without the name it is only talk.
        listener.hear("next step", isFinal: true)
        await until { flow.activity == .waiting && listener.isOpen }
        #expect(step(id) == "Step A")
        listener.hear("Hey Erlen next step", isFinal: true)
        await until { step(id) == "Step B" }
        await until { speaker.said.last?.contains("5 minutes") == true && listener.isOpen && flow.activity != .waiting }
        listener.hear("yes", isFinal: true)
        await until { !board.timers.runs.isEmpty }
        flow.setHandsFree(false)
    }

    /// The protocol screen covers the Bench tab, in either order of appearing and disappearing.
    @Test func theMicrophoneFollowsTheScreenInFront() async {
        flow.enter(.bench, handsFree: true)
        await until { flow.activity == .waiting }
        flow.enter(.steps, handsFree: true)
        flow.leave(.bench)
        #expect(!flow.isAway && flow.front == .steps)
        flow.enter(.bench, handsFree: true)
        flow.leave(.steps)
        #expect(!flow.isAway && flow.front == .bench)
        flow.leave(.bench)
        #expect(flow.isAway && flow.activity == .still)
        flow.setHandsFree(false)
    }
}
