import Foundation
import Lexicon
import Testing

@testable import Benchside

/// The second round of things found by throwing random talk at the app.
@MainActor @Suite struct LooseTalkTests {
    private let parser: IntentParser

    init() throws { parser = IntentParser(lexicon: try LabLexicon.bundled(), isInBook: BundledBook.has) }

    @Test(arguments: [
        "can you do 5 mins for the wash and 10 for the gel", "set 5 minutes for the wash and 10 minutes for the gel", "5 minutes for wash and 10 for gel",
    ])
    func twoTimersInOneSentence(said: String) {
        let expected = [NamedTime(name: "wash", duration: TimeSpan(5, .minutes)), NamedTime(name: "gel", duration: TimeSpan(10, .minutes))]
        #expect(parser.parse(said).intent == .startTimers(expected))
    }

    @Test(arguments: ["set a timer for 5 minutes for the wash", "spin for 5 minutes and wash for 10", "note 5 minutes for the wash and 10 for the gel"])
    func otherSentencesAreNotTwoTimers(said: String) {
        if case .startTimers = parser.parse(said).intent { Issue.record("\(said)") }
    }

    @Test func bothTimersStartAndAreTakenBackTogether() throws {
        let board = TimerBoard(alerts: FakeAlerts(), store: FakeTimerStore())
        let helper = BenchHelper(board: board, log: SessionLog(sessions: nil, notes: nil))
        let reply = try #require(helper.carryOut(parser.parse("5 mins for the wash and 10 for the gel").intent))
        #expect(board.timers.runs.count == 2 && reply.text.contains("Wash") && reply.text.contains("Gel"), "\(reply.text)")
        _ = helper.takeBack?()
        #expect(board.timers.runs.isEmpty)
    }

    @Test func waitNoTenIsACorrection() {
        var talk = Conversation(parser: parser)
        let five = Intent.startNamedTimer(name: nil, duration: TimeSpan(5, .minutes))
        _ = talk.hear("5 minute timer")
        talk.finish(.init("5 minutes."))
        talk.remember(five, canReplace: true)
        #expect(!talk.needsRewording("wait no 10"))
        _ = talk.hear("wait no 10")
        #expect(talk.phase == .ready(.startNamedTimer(name: nil, duration: TimeSpan(10, .minutes))) && talk.isReplacing, "\(talk.phase)")
    }

    private func volume(_ talk: Conversation, _ field: Field) -> Double? {
        guard case .answered(let answer) = talk.phase, case .volume(let volume)? = (answer.record.inputs + answer.record.results).first(where: { $0.field == field })?.value
        else { return nil }
        return volume.value(in: .milliliters)
    }

    @Test func aBareNumberCorrectsTheLastAnswer() {
        var talk = Conversation(parser: parser)
        for said in ["how much amp", "100x", "10 mils"] { _ = talk.hear(said) }
        #expect(volume(talk, .finalVolume) == 10)
        _ = talk.hear("nope 20")
        #expect(volume(talk, .finalVolume) == 20, "\(talk.phase)")
    }

    @Test func aThousandXIsAnAnswer() throws {
        var talk = Conversation(parser: parser)
        _ = talk.hear("i need like 50 mils of LB with kan whatever the normal is")
        _ = talk.hear("it's a thousand x")
        let stock = try #require(volume(talk, .stockVolume), "\(talk.phase)")
        #expect(abs(stock - 0.05) < 1e-9)
    }

    @Test func whyThatMuchIsInTheNumbers() {
        var talk = Conversation(parser: parser)
        _ = talk.hear("dilute my primer 100 micromolar to 10 in like 200 microliters")
        #expect(!talk.needsRewording("why that much"))
        _ = talk.hear("why that much")
        #expect(SpokenText().line(for: talk)?.contains("1 part in 10") == true, "\(talk.phase)")
        _ = talk.hear("nah make it 100 microliters")
        #expect(abs((volume(talk, .finalVolume) ?? 0) - 0.1) < 1e-9)
    }

    @Test func andAnotherOneAsksTheSame() {
        var talk = Conversation(parser: parser)
        _ = talk.hear("what's the molecular weight of tris")
        talk.finish(.init("121."))
        _ = talk.hear("and EDTA")
        #expect(talk.phase == .ready(.lookUp(LookUp(subject: "EDTA", wanted: .molarMass))))
    }

    @Test func aTubeGoesOnTheShelf() throws {
        guard case .thing(let request) = parser.parse("add a tube of BSA to the freezer").intent else { throw Missing() }
        #expect(request.action == .make && request.kind == .stock && request.name == "BSA" && request.details[.location] == .words("freezer"))
        #expect(parser.parse("add a tube").intent == .unrecognized("add a tube"))
    }

    @Test func theDayIsAskedAboutAndAddedTo() {
        for said in ["ok plan my day", "whats on my plate today", "what's the plan for today"] { #expect(parser.parse(said).intent == .day(nil), "\(said)") }
        #expect(parser.parse("add PCR at 2 to my day").intent == .day("PCR at 2"))
        #expect(parser.parse("put PCR on my plan at 2").intent == .day("PCR at 2"))
        #expect(parser.parse("what should i do now").intent == .command(.readStep))
        #expect(parser.parse("whats this step").intent == .command(.readStep))
    }

    @Test(arguments: [("Seventeen minutes left, time to watch the spin.", "seventeen"), ("10 minutes on the spin.", "wait no 10")])
    func aNumberAloneIsNotATime(answer: String, said: String) {
        #expect(TalkCheck(withDigits: parser.withDigits).passed(answer, known: [said]) == nil)
        #expect(TalkCheck(withDigits: parser.withDigits).passed("You have 10 minutes left.", known: ["Gel: 10 minutes left."]) != nil)
    }

    @Test func aRatioCanBeCorrected() {
        var talk = Conversation(parser: parser)
        _ = talk.hear("1 to 50 dilution in 10 mils")
        #expect(volume(talk, .stockVolume) == 0.2)
        _ = talk.hear("nah 1 to 100")
        #expect(volume(talk, .stockVolume) == 0.1, "\(talk.phase)")
    }

    @Test func theSameForAnotherAmount() throws {
        var talk = Conversation(parser: parser)
        _ = talk.hear("resuspend 25 nanomoles to 100 micromolar")
        #expect(!talk.needsRewording("same thing for 30"))
        _ = talk.hear("same thing for 30")
        let line = try #require(SpokenText().line(for: talk))
        #expect(line.contains("300 microliters"), "\(line)")
    }

    @Test func areYouSureSaysTheNumbersAgain() {
        var talk = Conversation(parser: parser)
        _ = talk.hear("1 to 50 dilution in 10 mils")
        #expect(talk.hear("are you sure") == .repeatAloud)
    }

    @Test(arguments: [("open the notebook", Page.notebook), ("show me my timers", .timers), ("go to settings", .settings), ("open protocols", .protocols)])
    func theTabsOpenByVoice(said: String, page: Page) {
        #expect(parser.parse(said).intent == .open(page))
    }

    @Test(arguments: [
        "B is the one with the buffer.", "It's safe, but not a party.", "Trust the process.", "The mix is your problem, not mine.",
        "Everything is spoken aloud, so answer in one or two short sentences.",
    ])
    func whatTheModelMustNotSay(answer: String) {
        #expect(TalkCheck(withDigits: parser.withDigits).passed(answer, known: []) == nil)
    }

    @Test func limitsAreForTheProtocol() {
        for said in ["is 4 degrees ok for overnight", "is 37 degrees hot", "would 10 minutes be enough"] { #expect(TalkCheck.isAboutLimits(said), "\(said)") }
        for said in ["is it a good day", "how long is the spin", "are you a real person"] { #expect(!TalkCheck.isAboutLimits(said), "\(said)") }
    }

    private struct Missing: Error {}
}
