import Foundation
import Lexicon
import Testing

@testable import Benchside

/// What Erlen says and does with a step's own words. The steps are made up.
@MainActor @Suite struct HelpTalkTests {
    private let board: TimerBoard
    private let desk: ProtocolDesk
    private let guide: StepGuide
    private let flow: VoiceFlow
    private let model = FakeInterpreter()
    private let id: UUID

    init() throws {
        let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { ProtocolFixtures.start })
        let board = TimerBoard(alerts: FakeAlerts(), store: FakeTimerStore(), now: { ProtocolFixtures.start })
        self.board = board
        let library = ItemKeeper<SavedProtocol>(store: FakeItemStore<SavedProtocol>())
        let content = ProtocolContent(
            name: "Tea", materials: [
                Material(name: "Milk", amount: .volume(Volume(30, .milliliters))), Material(name: "Sugar", notes: "To taste."),
            ],
            steps: [
                ProtocolStep(name: "Fill the kettle", notes: "Use cold water."),
                ProtocolStep(name: "Steep", notes: "Leave the leaves for 5 minutes. Cover the pot."),
                ProtocolStep(name: "Cool", notes: "Let it stand for 20 to 30 min at room temperature."),
                ProtocolStep(name: "Mix the syrup", notes: "Dilute the syrup to 2 mM in water."),
                ProtocolStep(name: "Warm the cups", temperature: Temperature(40, .celsius)),
                ProtocolStep(name: "Chill the rest", notes: "Leave in the fridge overnight. Add 10 mL lemon juice."),
            ])
        let saved = try #require(library[try library.add(content)])
        desk = ProtocolDesk(
            runs: FakeItemStore<FollowedRun>(), library: library, timers: board, log: log, now: { ProtocolFixtures.start }, startsTimers: { false })
        guide = StepGuide(desk: desk, library: library, board: board, now: { ProtocolFixtures.start })
        let waits = FakeClock()
        flow = VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: FakeListener(), speaker: FakeSpeaker(), phrases: [],
            interpreter: model, wait: { await waits.wait($0) })
        flow.guide = guide
        flow.things = ThingDesk([guide])
        let helper = BenchHelper(board: board, log: log, now: { ProtocolFixtures.start }, pickLine: { 1 })
        flow.carryOut = { helper.carryOut($0) }
        let guide = guide
        flow.didAnswer = { guide.keep(LoggedCalculation($0.record)) }
        id = try desk.start(saved)
        guide.appear(id)
    }

    private func type(_ text: String) async {
        flow.submit(typed: text)
        await settle()
    }

    private func go(to step: Int) throws { for _ in 1..<step { try desk.next(id) } }

    private var reply: String? {
        if case .done(let reply) = flow.conversation.phase { reply.text.replacingOccurrences(of: "\u{00A0}", with: " ") } else { nil }
    }
    private var times: [TimeSpan?] { board.timers.runs.map(\.program.singleTime) }

    // MARK: Arriving

    @Test func aTimeInTheTextIsOfferedAndYesStartsIt() async throws {
        await type("next")
        #expect(reply == "Step 2 of 6. Steep. 5 min. Want the timer?")
        await type("yes")
        #expect(times == [TimeSpan(5, .minutes)] && desk[id]?.timers.count == 1)
        // The protocol itself is as it was.
        #expect(desk[id]?.run.current?.step.timer == nil)
    }

    @Test func startTheTimerMeansTheOneInTheText() async throws {
        try go(to: 2)
        await type("start the timer")
        await type("start the timer")
        #expect(times == [TimeSpan(5, .minutes)] && reply == Copy.text("steps.timer.already"))
    }

    @Test func aRangeIsNeverPickedForThePerson() async throws {
        try go(to: 2)
        await type("next")
        #expect(reply == "Step 3 of 6. Cool. 20 min or 30 min? Say which one to start.")
        await type("yes")
        #expect(board.timers.runs.isEmpty)
        await type("start the thirty minute one")
        #expect(times == [TimeSpan(30, .minutes)] && desk[id]?.timers.count == 1)
        await type("the thirty minute one")
        #expect(board.timers.runs.count == 1)
    }

    @Test func somethingToWorkOutIsOfferedAndAskedFor() async throws {
        try go(to: 3)
        await type("next")
        #expect(reply == "Step 4 of 6. Mix the syrup. There is something to work out: Dilution. Do it now?")
        await type("yes")
        await type("10 millimolar")
        await type("50 milliliters")
        guard case .proposed(let proposal) = flow.conversation.phase else { Issue.record("\(flow.conversation.phase)"); return }
        // The step gave one of the numbers, so silence is not a yes.
        #expect(proposal.needsYes && proposal.request[.targetConcentration] == .molarConcentration(MolarConcentration(2, .millimolar)))
        await type("yes")
        let step = try #require(desk[id]?.run.current?.id)
        #expect(desk[id]?.workedOut?[step]?.map(\.record.kind) == [.dilution])
    }

    @Test func aTemperatureIsSaid() async throws {
        try go(to: 4)
        await type("next")
        #expect(reply == "Step 5 of 6. Warm the cups. 40 °C.")
    }

    @Test func overnightIsATimeToSay() async throws {
        try go(to: 5)
        await type("next")
        #expect(reply == "Step 6 of 6. Chill the rest. It runs overnight. Want a timer?")
        await type("yes")
        await type("fourteen hours")
        #expect(times == [TimeSpan(14, .hours)] && desk[id]?.timers.count == 1)
    }

    // MARK: Asking

    @Test func answersAreTheSavedWords() async throws {
        try go(to: 3)
        await type("how long")
        #expect(reply == "Let it stand for 20 to 30 min at room temperature.")
        await type("how long is this step")
        #expect(reply == "Let it stand for 20 to 30 min at room temperature.")
        await type("what temperature")
        #expect(reply == "Let it stand for 20 to 30 min at room temperature.")
        await type("how long do I steep the leaves")
        #expect(reply == "Step 2. Steep. Leave the leaves for 5 minutes.")
        await type("how much milk")
        #expect(reply == "Milk, 30 mL.")
        await type("how much of the lemon juice")
        #expect(reply == "Step 6. Chill the rest. Add 10 mL lemon juice.")
        await type("what do I need")
        #expect(reply == "Milk, 30 mL. Sugar, To taste.")
        await type("which step has the kettle")
        #expect(reply == "Step 1. Fill the kettle.")
        await type("how many steps are left")
        #expect(reply == "4 steps left, with this one.")
        await type("how fast")
        #expect(reply == Copy.text("protocol.say.missing"))
        #expect(board.timers.runs.isEmpty)
    }

    /// The model picks a sentence, and the sentence is what is said.
    @Test func theModelOnlyChoosesTheSentence() async throws {
        model.picks["should I put a lid on"] = 4
        await type("should I put a lid on")
        #expect(reply == "Step 2. Steep. Cover the pot.")
        // Out of the list means nothing was found.
        model.picks["who drinks all this"] = 99
        await type("who drinks all this")
        #expect(reply == nil)
    }

    /// Away from the protocol these words mean what they did before.
    @Test func onlyWhileAProtocolIsOnScreen() async throws {
        guide.disappear(id)
        await type("how much milk")
        #expect(reply != "Milk, 30 mL." && model.askedAbout.isEmpty)
    }

    // MARK: Working it out

    @Test func withNothingToWorkOutItSaysSo() async throws {
        await type("help me with the math")
        #expect(reply == Copy.text("protocol.say.math.none"))
    }

    @Test func whatCannotBeAskedForOpensOnThePage() throws {
        var content = ProtocolFixtures.content(["Set up a master mix for all the reactions"])
        content.name = "Mixing"
        let mixing = try #require(guide.library[try guide.library.add(content)])
        let other = try desk.start(mixing)
        guide.appear(other)
        let item = try #require(desk[other])
        guard case .said = guide.workOut(item) else { Issue.record("not said"); return }
        #expect(guide.calculating?.tool == .masterMix)
    }

    // MARK: On the page

    @Test func aSecondTimerKeepsTheFirst() throws {
        try go(to: 3)
        let offers = StepHelps.of(try #require(desk[id]?.run.current?.step)).offers
        for offer in offers { try desk.startTimer(id, offer) }
        #expect(times.count == 2 && desk[id]?.allTimers == Set(board.timers.runs.map(\.id)))
    }

    /// The page counts the timers it found, so it must not say in the next line that they have no time.
    @Test func timesInTheTextAreNotCalledMissing() throws {
        let steps = try #require(desk[id]?.run.steps.map(\.step))
        #expect(BeforeStart(materials: [], steps: steps).times.map(\.screen) == ["3 steps have no set time."])
    }

    @Test func theOverviewCounts() throws {
        let steps = try #require(desk[id]?.run.steps.map(\.step))
        #expect(ProtocolText().overview(steps) == "6 steps, 3 timers, 1 calculation")
        #expect(ProtocolText().overview([ProtocolStep(name: "Step A")]) == ProtocolText().stepCount(1))
    }
}

/// The numbers of a step, put into a calculator.
@MainActor @Suite struct StepCalculatorTests {
    private func filled(_ calculator: Calculator, _ known: [Field: RecordedValue]) -> CalculatorForm {
        var form = CalculatorForm(calculator)
        form.fill(known, locale: Locale(identifier: "en_US"))
        return form
    }

    private func shown(_ form: CalculatorForm, _ field: Field) -> String? {
        form.lines.first { $0.field == field }.map { "\(form.text($0.field)) \(form.unit($0)?.symbol ?? "")" }
    }

    @Test func onlyWhatIsKnownIsFilledIn() {
        let form = filled(.dilution, [
            .targetConcentration: .molarConcentration(MolarConcentration(50, .millimolar)), .finalVolume: .volume(Volume(50, .microliters)),
        ])
        #expect(shown(form, .targetConcentration) == "50 mM" && shown(form, .finalVolume) == "50 µL")
        #expect(form.text(.stockConcentration) == "")
    }

    @Test func everyToolOpensACalculator() {
        for tool in StepCalculation.Tool.allCases {
            let made = StepCalculation(tool: tool)
            #expect((made.calculator == nil) == (tool == .masterMix))
            #expect(!made.title.contains("."), "\(tool)")
        }
    }

    @Test func aForceAndAPercent() {
        #expect(shown(filled(.speed, [.force: .force(CentrifugalForce(12000, .timesGravity))]), .force)?.hasPrefix("12000 ") == true)
        #expect(shown(filled(.gel, [.percent: .percentWeightVolume(PercentWeightVolume(1.5, .percent))]), .percent)?.hasPrefix("1.5 ") == true)
    }
}
