import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Filling a plate and ticking off a master mix by voice, from the words to what is saved.
@MainActor @Suite struct FillTalkTests {
    private final class Clock { var now = Date.now }
    private let clock = Clock()
    private let us = Locale(identifier: "en_US")
    private let plates = ItemKeeper(store: FakeItemStore<PlateSheet>())
    private let mixes = ItemKeeper(store: FakeItemStore<MixSheet>())
    private let library = ItemKeeper<SavedProtocol>(store: FakeItemStore<SavedProtocol>())
    private let desk: ProtocolDesk
    private let guide: StepGuide
    private let filling: FillHandler
    private let flow: VoiceFlow
    private let speaker = FakeSpeaker()

    init() throws {
        let clock = clock
        let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { clock.now })
        let board = TimerBoard(alerts: FakeAlerts(), store: FakeTimerStore(), now: { clock.now })
        desk = ProtocolDesk(runs: FakeItemStore<FollowedRun>(), library: library, timers: board, log: log, now: { clock.now }, startsTimers: { false })
        guide = StepGuide(desk: desk, library: library, board: board, now: { clock.now })
        filling = FillHandler(plates: plates, mixes: mixes, locale: us, now: { clock.now })
        filling.steps = guide
        guide.filling = filling
        let waits = FakeClock()
        flow = VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: FakeListener(), speaker: speaker, phrases: [],
            wait: { await waits.wait($0) })
        flow.guide = guide
        flow.things = ThingDesk([filling, guide])
        let helper = BenchHelper(board: board, log: log, now: { clock.now }, pickLine: { 1 })
        flow.carryOut = { helper.carryOut($0) }
        flow.takeBackLast = { helper.takeBack }
    }

    private func type(_ text: String) async {
        clock.now += 5
        flow.submit(typed: text)
        await settle()
    }

    /// Four wells, a sample in each, 10 µL.
    private func plate(_ name: String = "Plate 2", filled: Int = 0) throws -> UUID {
        var sheet = PlateSheet(shape: GridShape(rows: 1, columns: 4))
        sheet.map.name = name
        sheet.map.addSamples("Control, Blank, Mutant, Ladder")
        try sheet.map.layOut(copies: 1)
        sheet.map.volume = Volume(10, .microliters)
        sheet.stage = .filling
        for well in sheet.map.plan.prefix(filled) { _ = sheet.tap(well, at: clock.now) }
        plates.put(sheet)
        return sheet.id
    }

    private func mix(ticked: Int = 0) throws -> UUID {
        var sheet = MixSheet()
        sheet.reagents = [.init(name: "2X mix", volume: "12.5"), .init(name: "primer", volume: "1.25")]
        (sheet.reactions, sheet.extra, sheet.isMixing) = ("10", "0", true)
        for row in try plan(sheet).rows.prefix(ticked) { sheet.toggle(row, at: clock.now) }
        mixes.put(sheet)
        return sheet.id
    }

    private func plan(_ sheet: MixSheet) throws -> MixSheet.Plan {
        guard case .done(let plan) = sheet.outcome(locale: us) else { throw CancellationError() }
        return plan
    }

    private func run() throws -> UUID {
        var content = ProtocolFixtures.content(["Step A", "Step B", "Step C"])
        content.name = "Miniprep"
        let id = try library.add(content)
        return try desk.start(try #require(library[id]))
    }

    private func filled(_ id: UUID) -> [String] { plates[id]?.map.filled.map(\.name).sorted() ?? [] }
    private func step(_ id: UUID) -> String? { desk[id]?.run.current?.step.name }
    private var reply: String {
        if case .done(let reply) = flow.conversation.phase { reply.text.replacingOccurrences(of: "\u{00A0}", with: " ") } else { "" }
    }
    /// What he would say aloud.
    private var spoken: String {
        if case .done(let reply) = flow.conversation.phase { reply.spoken.replacingOccurrences(of: "\u{00A0}", with: " ") } else { "" }
    }
    private var choices: [ThingRequest.Choice] {
        if case .thing(.ask(let question)) = flow.conversation.phase { question.choices } else { [] }
    }

    // MARK: Plates

    @Test func theFirstNextOnlyReadsOutAndTheSecondMarks() async throws {
        let id = try plate()
        filling.appear(.plate(id))
        await type("next")
        #expect(filled(id).isEmpty, "A1 was not read out before.")
        #expect(reply.contains("A1, Control, 10 µL") && reply.contains(Copy.text("fill.sayNext")))
        await type("next")
        #expect(filled(id) == ["A1"] && reply == "A1 is in. Next, A2, Blank, 10 µL.")
        #expect(spoken.contains("10 microliters") && speaker.said.isEmpty, "Typed phrases get a silent answer.")
        await type("in")
        #expect(filled(id) == ["A1", "A2"] && reply == "A2 is in. Next, A3, Mutant, 10 µL.")
    }

    @Test func whatChangedByTouchIsReadOutBeforeItIsMarked() async throws {
        let id = try plate()
        filling.appear(.plate(id))
        await type("where was I")
        var sheet = try #require(plates[id])
        _ = sheet.tap(Well(row: 0, column: 0))
        plates.put(sheet)
        await type("next")
        #expect(filled(id) == ["A1"] && reply.contains("A2, Blank"))
        sheet = try #require(plates[id])
        sheet.map.volume = Volume(20, .microliters)
        plates.put(sheet)
        await type("next")
        #expect(filled(id) == ["A1"] && reply.contains("20 µL"), "The volume that was read out is not the one on screen.")
        await type("next")
        #expect(filled(id) == ["A1", "A2"])
    }

    @Test func afterALongPauseItIsReadOutAgain() async throws {
        let id = try plate()
        filling.appear(.plate(id))
        await type("where was I")
        clock.now += FillHandler.remembers
        await type("next")
        #expect(filled(id).isEmpty && reply.contains("A1"))
    }

    @Test func backUndoesOneAndSaysWhereThingsStand() async throws {
        let id = try plate(filled: 2)
        filling.appear(.plate(id))
        await type("back")
        #expect(filled(id) == ["A1"] && reply == "A2 is not in. Next, A2, Blank, 10 µL.")
        await type("back")
        await type("back")
        #expect(filled(id).isEmpty && reply.hasPrefix(Copy.text("kept.undoNothing")))
    }

    @Test(arguments: ["next", "it's in"])
    func scratchThatTakesTheMarkAway(word: String) async throws {
        let id = try plate()
        filling.appear(.plate(id))
        await type("where was I")
        await type(word)
        #expect(filled(id) == ["A1"])
        await type("scratch that")
        #expect(filled(id).isEmpty)
    }

    @Test func scratchThatNeverTakesBackALaterTap() async throws {
        let id = try plate()
        filling.appear(.plate(id))
        await type("where was I")
        await type("next")
        var sheet = try #require(plates[id])
        _ = sheet.tap(Well(row: 0, column: 3))
        plates.put(sheet)
        await type("scratch that")
        #expect(filled(id) == ["A1", "A4"] && reply == Copy.text("kept.changed"))
    }

    @Test func afterTheLastWellNothingIsMarked() async throws {
        let id = try plate(filled: 3)
        filling.appear(.plate(id))
        await type("where was I")
        await type("next")
        #expect(filled(id).count == 4 && reply == "A4 is in. Every well is in.")
        await type("next")
        #expect(filled(id).count == 4 && reply == Copy.text("fill.plate.done"))
        await type("back")
        #expect(filled(id).count == 3 && reply.contains("A4"))
    }

    /// "Next next" may be one word and its echo.
    @Test func anEchoIsAskedAbout() async throws {
        let id = try plate()
        filling.appear(.plate(id))
        await type("where was I")
        await type("next next")
        #expect(filled(id).isEmpty)
        await type("yes")
        #expect(filled(id) == ["A1"])
    }

    @Test func skippingMarksNothing() async throws {
        let id = try plate()
        filling.appear(.plate(id))
        await type("skip")
        #expect(filled(id).isEmpty && reply.contains("A1"))
    }

    // MARK: Left half done

    @Test func aPlateLeftHalfDoneGoesOnFromAnotherPage() async throws {
        let id = try plate(filled: 1)
        await type("back")
        #expect(filled(id) == ["A1"] && reply.hasPrefix("Plate 2: next is A2"), "The last tap was not said, so it stays.")
        await type("next")
        #expect(filled(id) == ["A1", "A2"])
    }

    @Test func aPlateNobodyStartedIsLeftAlone() async throws {
        let id = try plate()
        await type("next")
        #expect(filled(id).isEmpty && reply == Copy.text("steps.none"))
        await type("it's in")
        #expect(filled(id).isEmpty && reply == Copy.text("fill.none"))
    }

    @Test func paintingIsNotFilling() async throws {
        let id = try plate(filled: 1)
        var sheet = try #require(plates[id])
        sheet.stage = .painting
        plates.put(sheet)
        filling.appear(.plate(id))
        for word in ["next", "in", "back"] { await type(word) }
        #expect(filled(id) == ["A1"])
    }

    @Test func thePageInFrontWinsOverOneLeftHalfDone() async throws {
        let old = try plate("Old", filled: 1), new = try plate("New")
        filling.appear(.plate(new))
        await type("where was I")
        await type("next")
        #expect(filled(old) == ["A1"] && filled(new) == ["A1"])
    }

    // MARK: Master mix

    @Test func aMixIsTickedOffTheSameWay() async throws {
        let id = try mix()
        filling.appear(.mix(id))
        await type("next")
        #expect(mixes[id]?.added.isEmpty == true && reply.contains("2X mix, 125 µL"))
        await type("it's in")
        #expect(mixes[id]?.added.count == 1 && reply.contains("primer, 12.5 µL"))
        await type("next")
        #expect(mixes[id]?.added.count == 2 && reply.hasSuffix(Copy.text("fill.mix.done")))
        await type("back")
        #expect(mixes[id]?.added.count == 1 && reply.contains("primer"))
    }

    @Test func aReagentWhoseAmountChangedIsLeftToThePerson() async throws {
        let id = try mix(ticked: 2)
        var sheet = try #require(mixes[id])
        sheet.reactions = "20"
        mixes.put(sheet)
        filling.appear(.mix(id))
        await type("next")
        #expect(mixes[id]?.added == sheet.added && reply == Copy.text("fill.mix.look"))
    }

    // MARK: With a protocol

    @Test func theProtocolOnScreenKeepsNext() async throws {
        let id = try plate(filled: 1), run = try run()
        filling.appear(.plate(id))
        guide.appear(run)
        await type("next")
        #expect(step(run) == "Step B" && filled(id) == ["A1"])
        await type("it's in")
        #expect(step(run) == "Step B" && filled(id) == ["A1"], "\"In\" is not a word for a step.")
    }

    @Test func thePlateOnScreenKeepsNext() async throws {
        let id = try plate(filled: 1), run = try run()
        filling.appear(.plate(id))
        await type("where was I")
        await type("next")
        #expect(step(run) == "Step A" && filled(id) == ["A1", "A2"])
    }

    @Test func withNeitherInFrontItAsksOnce() async throws {
        let id = try plate(filled: 1), run = try run()
        await type("next")
        #expect(choices.count == 2 && filled(id) == ["A1"] && step(run) == "Step A")
        await type("plate 2")
        #expect(filled(id) == ["A1"] && reply.contains("A2"), "Picking it only reads it out.")
        await type("next")
        #expect(filled(id) == ["A1", "A2"] && step(run) == "Step A" && choices.isEmpty)
    }

    @Test func pickingTheProtocolOpensIt() async throws {
        let id = try plate(filled: 1), run = try run()
        await type("next")
        await type("miniprep")
        #expect(guide.opening == run && filled(id) == ["A1"] && step(run) == "Step A")
    }

    // MARK: Words

    @Test(arguments: ["in", "it's in", "That's in.", "next well", "next reagent"])
    func wordsForIn(said: String) throws {
        #expect(IntentParser(lexicon: try LabLexicon.bundled()).parse(said).intent == .thing(FillWords.isIn))
    }

    @Test(arguments: [
        "it's not in", "is it in", "it's in the fridge", "what's in", "put it in", "in box A", "in ten minutes", "next free spot",
        "the primer is in the freezer", "note it's in", "next week",
    ])
    func otherWordsMarkNothing(said: String) async throws {
        let id = try plate()
        filling.appear(.plate(id))
        await type("where was I")
        await type(said)
        #expect(filled(id).isEmpty, "\(said)")
    }
}
