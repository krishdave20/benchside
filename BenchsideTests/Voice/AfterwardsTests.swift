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
    func aWrongTimerIsReplaced(correction: String) async {
        await type("start a fifty minute timer for the gel")
        await type(correction)
        #expect(minutes == [15])
        #expect(board.timers.runs.first?.name == "gel")
    }

    @Test func aNewTimerReplacesNothing() async {
        await type("set a timer for fifty minutes")
        await type("no, fifteen")
        #expect(minutes == [15])
        await type("set a timer for two minutes")
        #expect(minutes.count == 2)
    }

    /// It used to change the calculation from before the timer.
    @Test func aCorrectionIsNeverAboutAnOlderCalculation() async {
        await type("how much 100x amp for 10 mL")
        await type("yes")
        await type("set a timer for fifty minutes")
        await type("no, fifteen")
        #expect(minutes == [15])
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

    @Test(arguments: [
        "nope, set a five minute timer", "no do this instead, start a five minute timer", "oops I meant set a five minute timer",
        "nah, set a timer for five minutes instead",
    ])
    func nopeDoThisInstead(words: String) async {
        await type("set a timer for fifty minutes")
        await type(words)
        #expect(minutes == [5])
    }

    /// The timer was fine. It was only the wrong moment for something else.
    @Test func anotherKindOfThingReplacesNothing() async {
        await type("set a timer for fifty minutes")
        await type("no, note the pellet was loose")
        #expect(minutes == [50] && notes == ["the pellet was loose"])
    }

    @Test(arguments: ["oops", "whoops", "my bad", "oops, scratch that", "nope, undo that", "nope not that"])
    func oopsTakesItBack(words: String) async {
        await type("set a timer for five minutes")
        await type(words)
        #expect(minutes.isEmpty)
    }

    @Test(arguments: ["no way", "nope", "oops I dropped it", "nah", "no do that"])
    func aNoAloneTakesNothingBack(words: String) async {
        await type("set a timer for five minutes")
        await type(words)
        #expect(minutes == [5])
    }

    // MARK: Reminders

    @Test func aReminderIsATimerWithAName() async {
        await type("remind me in 40 minutes to check the plates")
        #expect(minutes == [40] && board.timers.runs.first?.name == "check the plates")
        await type("no, fifteen")
        await type("yes")
        #expect(minutes == [15] && board.timers.runs.first?.name == "check the plates")
    }

    @Test func aReminderWithoutATimeAsks() async {
        await type("remind me to order tips")
        #expect(flow.conversation.phase == .askingTime(name: "order tips", wasUnclear: false))
        await type("ten minutes")
        #expect(minutes == [10] && board.timers.runs.first?.name == "order tips")
    }

    /// Clock times and time courses are never timers. `ReminderTalkTests` has what happens to them.
    @Test(arguments: [
        "remind me to take an OD every thirty minutes six times", "remind me to take the plates out tomorrow at 9 am",
        "remind me to take the plates out at nine", "remind me in 2 days at 9 am to split cells",
    ])
    func aReminderByTheClockIsNotATimer(phrase: String) async {
        await type(phrase)
        await type("yes")
        #expect(board.timers.runs.isEmpty)
    }

    @Test func clockTimesCountFromNow() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let noon = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 12)))
        func hours(_ hour: Int, _ period: ClockTime.Period?, _ day: Reminder.Day?) -> Double? {
            Reminder(text: "x", when: .at(ClockTime(hour: hour, minute: 0, period: period), day: day))
                .duration(from: noon, calendar: calendar)?.value(in: .hours)
        }
        #expect(hours(3, .pm, nil) == 3)
        #expect(hours(9, .am, nil) == 21)
        #expect(hours(9, .am, .today) == nil, "already over")
        #expect(hours(1, .pm, .tomorrow) == 25)
        #expect(hours(12, .am, nil) == 12)
        #expect(hours(15, nil, nil) == 3)
        #expect(hours(15, .pm, nil) == nil)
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
