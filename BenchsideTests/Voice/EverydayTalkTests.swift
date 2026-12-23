import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Things people say without thinking about how, found by throwing random talk at the app.
@MainActor @Suite struct EverydayTalkTests {
    private let parser: IntentParser

    init() throws { parser = IntentParser(lexicon: try LabLexicon.bundled()) }

    private func timer(_ conversation: Conversation) -> TimeSpan? {
        if case .ready(.startNamedTimer(_, let time)) = conversation.phase { time } else { nil }
    }

    @Test(arguments: [("minutes", 300.0), ("seconds", 5), ("minutes obviously", 300)])
    func aTimerWithoutAUnitTakesOneWord(said: String, seconds: Double) {
        var talk = Conversation(parser: parser)
        #expect(!talk.needsRewording("set a timer for 5"))
        _ = talk.hear("set a timer for 5")
        #expect(SpokenText().line(for: talk) == SpokenText.whichUnit(5))
        _ = talk.hear(said)
        #expect(timer(talk)?.value(in: .seconds) == seconds, "\(talk.phase)")
    }

    @Test func theNumberCanStillChange() {
        var talk = Conversation(parser: parser)
        _ = talk.hear("set a timer for 5")
        _ = talk.hear("wait no 10")
        #expect(SpokenText().line(for: talk) == SpokenText.whichUnit(10), "\(talk.phase)")
        _ = talk.hear("minutes")
        #expect(timer(talk)?.value(in: .minutes) == 10)
    }

    @Test func nahMakeItIsACorrection() {
        var talk = Conversation(parser: parser)
        _ = talk.hear("timer 30 sec")
        let first = timer(talk)
        talk.finish(.init("30 seconds."))
        talk.remember(.startNamedTimer(name: nil, duration: first), canReplace: true)
        _ = talk.hear("nah make it 45")
        #expect(timer(talk)?.value(in: .seconds) == 45 && talk.isReplacing, "\(talk.phase)")
    }

    @Test(arguments: [
        ("what's 5 times 7", "35"), ("whats 12 percent of 80", "9.6"), ("half of 250 mils", "125 mils"), ("what is 10 divided by 4", "2.5"),
        ("okay so what's twelve plus eight", "20"),
    ])
    func sumsAreWorkedOut(said: String, answer: String) {
        #expect(Arithmetic.read(parser.withDigits(said))?.answer == answer)
        var talk = Conversation(parser: parser)
        _ = talk.hear(said)
        guard case .done(let reply) = talk.phase else { Issue.record("\(talk.phase)"); return }
        #expect(reply.text.hasSuffix("\(answer)."))
    }

    @Test(arguments: ["dilute 1 to 100", "set a timer for 10 minutes", "10 x 5", "what's 5 divided by 0", "spin at 5 times the speed"])
    func theRestIsNoSum(said: String) { #expect(Arithmetic.read(parser.withDigits(said)) == nil) }

    @Test(arguments: ["ok", "um", "mmm", "uhhh", ".", "stop", "cool"])
    func aSoundIsNoRequest(said: String) {
        var talk = Conversation(parser: parser)
        #expect(!talk.needsRewording(said))
        _ = talk.hear(said)
        #expect(talk.phase == .idle)
    }

    @Test(arguments: ["were out of tips", "we're out of tips", "put tips on the list", "im low on tips"])
    func tipsGoOnTheList(said: String) {
        #expect(parser.parse(said).intent == .thing(.init(action: .make, kind: .lowItem, name: "tips")))
    }

    /// The model wrote "nanomoles" down when it was asked what they are.
    @Test func aQuestionIsNeverMadeIntoANote() {
        #expect(parser.accept("note nanomoles", insteadOf: "whats nanomoles anyway") == nil)
        #expect(parser.accept("note the gel ran hot", insteadOf: "please jot for me the gel ran hot") != nil)
    }

    @Test func aHundredXStockIsUsedAtOneX() {
        var talk = Conversation(parser: parser)
        for said in ["how much amp", "100x", "10 mils"] { _ = talk.hear(said) }
        guard case .answered(let answer) = talk.phase else { Issue.record("\(talk.phase)"); return }
        #expect(answer.request[.finalVolume] == .volume(Volume(10, .milliliters)))
    }

    @Test func theSecondStrengthHasTheSameUnit() {
        var talk = Conversation(parser: parser)
        _ = talk.hear("dilute my primer 100 micromolar to 10 in like 200 microliters")
        guard case .answered(let answer) = talk.phase else { Issue.record("\(talk.phase)"); return }
        #expect(answer.request[.targetConcentration] == .molarConcentration(MolarConcentration(10, .micromolar)))
    }

    /// Nothing that is still open keeps him from hearing something else.
    @Test func sayItAgainDoesNotTrapAnyone() {
        var talk = Conversation(parser: parser)
        _ = talk.hear("how much 100 x amp for 10 mL and 20 mL")
        guard case .asking(let question) = talk.phase, question.kind == .sayAgain else { return }
        #expect(talk.needsRewording("thanks dude that was weird"))
    }

    @Test(arguments: ["45 seconds on the clock.", "Done.", "Same note: nanomoles.", "It's on your list."])
    func aChatNeverSaysItDidSomething(answer: String) {
        #expect(TalkCheck(withDigits: parser.withDigits).passed(answer, known: ["45"]) == nil)
    }

    @Test(arguments: ["i spilled ethidium bromide on my glove", "can i drink the ethanol", "it splashed on my left hand"])
    func dangerIsForTheDataSheet(said: String) { #expect(TalkCheck.isAboutSafety(said)) }

    @Test(arguments: ["i got a note on my desk", "can i eat now", "the gel ran off"])
    func theRestIsNoDanger(said: String) { #expect(!TalkCheck.isAboutSafety(said)) }
}
