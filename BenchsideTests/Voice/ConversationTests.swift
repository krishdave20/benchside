import Lexicon
import Testing

@testable import Benchside

@Suite struct ConversationTests {
    static let phrases = (try? PhraseFixture.load("phrases")) ?? []
    let parser: IntentParser

    init() throws { parser = IntentParser(lexicon: try LabLexicon.bundled()) }

    private func after(_ phrases: String...) -> Conversation {
        var conversation = Conversation(parser: parser)
        for phrase in phrases { _ = conversation.hear(phrase) }
        return conversation
    }

    private func proposal(_ conversation: Conversation) throws -> Conversation.Proposal {
        guard case .proposed(let proposal) = conversation.phase else { throw Unexpected(phase: conversation.phase) }
        return proposal
    }

    private func question(_ conversation: Conversation) throws -> Conversation.Question {
        guard case .asking(let question) = conversation.phase else { throw Unexpected(phase: conversation.phase) }
        return question
    }

    private func answer(_ conversation: Conversation) throws -> Conversation.Answer {
        guard case .answered(let answer) = conversation.phase else { throw Unexpected(phase: conversation.phase) }
        return answer
    }

    private struct Unexpected: Error { let phase: Conversation.Phase }

    // MARK: Confidence decides

    /// The safety rule, checked on every fixture phrase: a sum with a number missing or in doubt is
    /// never worked out, and anything assumed is told with the result.
    @Test(arguments: phrases) func onlyWhatIsCompleteIsWorkedOut(fixture: PhraseFixture) {
        guard case .answered(let answer) = after(fixture.phrase).phase else { return }
        let parsed = parser.parse(fixture.phrase)
        #expect(parsed.confidence > .low)
        #expect(answer.issues == parsed.issues)
    }

    @Test(arguments: phrases) func lowConfidenceNeverActs(fixture: PhraseFixture) {
        guard parser.parse(fixture.phrase).confidence == .low else { return }
        var conversation = after(fixture.phrase, "yes")
        conversation.confirm()
        if case .answered = conversation.phase { Issue.record("acted on a low confidence phrase") }
    }

    @Test func aClearSumIsAnsweredAtOnce() throws {
        let conversation = after("how much 100x amp for 10 mL")
        let volume = try answer(conversation).record.results.first?.value.quantity as? Volume
        #expect(close(try #require(volume), Volume(100, .microliters)))
    }

    /// A wrong number has to be heard before it is pipetted.
    @Test func theAnswerSaysTheNumbersItWasMadeFrom() throws {
        let line = try #require(SpokenText().line(for: after("how much 100x amp for 500 mikes")))
        #expect(line.contains("100 X") && line.contains("500 microliters"))
        #expect(line.contains(IntentText().issue(try #require(parser.parse("how much 100x amp for 500 mikes").issues.first))))
    }

    /// Two recognizers heard different numbers.
    @Test func aDoubtfulSumWaitsForAYes() throws {
        var conversation = after("how much 100x amp for 10 mL")
        conversation.doubt()
        _ = try proposal(conversation)
        _ = conversation.hear("yeah that's right")
        _ = try answer(conversation)
    }

    // MARK: Saying no

    @Test(arguments: ["no", "no no", "nope", "that's wrong"]) func noAsksForTheRightValue(phrase: String) throws {
        let conversation = after("how much 100x amp for 10 mL", phrase)
        #expect(try question(conversation).kind == .newValue)
    }

    @Test(arguments: ["cancel", "never mind", "scratch that"]) func cancelDropsIt(phrase: String) {
        var conversation = after("how much 100x amp for 10 mL")
        conversation.doubt()
        _ = conversation.hear(phrase)
        #expect(conversation.phase == .notice(.dropped))
    }

    @Test func aCorrectionIsWorkedOutAgain() throws {
        let conversation = after("how much 100x amp for 10 mL", "no, make that eighty microliters")
        #expect(try answer(conversation).request[.finalVolume] == .volume(Volume(80, .microliters)))
        let afterNo = after("how much 100x amp for 10 mL", "no", "eighty microliters")
        #expect(try answer(afterNo).request[.finalVolume] == .volume(Volume(80, .microliters)))
    }

    @Test func otherTalkIsNoAnswer() throws {
        var conversation = after("how much 100x amp for 10 mL")
        conversation.doubt()
        _ = conversation.hear("is the centrifuge free")
        #expect(try proposal(conversation).wasUnclear)
    }

    @Test func aNewCompleteRequestReplacesTheOldOne() throws {
        let conversation = after("how much 100x amp for 10 mL", "how much agarose for 100 mL at 1.2%")
        #expect(try answer(conversation).request.kind == .agaroseGel)
    }

    // MARK: Questions

    @Test func asksForWhatIsMissing() throws {
        let asked = after("how much kan for ten mils")
        #expect(try question(asked).kind == .missing(.field(.stockConcentration)))
        let answered = after("how much kan for ten mils", "fifty milligrams per milliliter")
        #expect(try answer(answered).request[.stockConcentration]
            == .massConcentration(MassConcentration(50, .milligramsPerMilliliter)))
    }

    @Test(arguments: [
        ["how much kan for ten mils", "fifty milligrams per milliliter"],
        ["how much kan for ten mils", "no, fifty milligrams per milliliter"],
    ])
    func anAnswerFinishesTheSum(phrases: [String]) throws {
        _ = try answer(after(phrases[0], phrases[1]))
    }

    @Test func anAnswerThatDoesNotFitIsAskedAgain() throws {
        let question = try question(after("how much kan for ten mils", "purple"))
        #expect(question.wasUnclear)
        #expect(question.kind == .missing(.field(.stockConcentration)))
    }

    @Test func aNoteIsNeverTakenAsAnAnswer() {
        let conversation = after("how much agarose for a one point five percent gel", "note, 50 mL looked cloudy")
        #expect(conversation.phase == .ready(.note("50 mL looked cloudy")))
    }

    @Test func aLikelyMishearingIsToldWithTheResult() throws {
        let answer = try answer(after("how much 1000x can for 500 mils"))
        #expect(answer.issues.contains(.possibleMishearing(heard: "can", meant: "kanamycin")))
    }

    // MARK: Numbers that cannot work

    @Test func impossibleNumbersAreRefusedAndCanBeFixed() throws {
        let phrase = "dilute 10 micromolar to 100 millimolar in 200 microliters"
        let conversation = after(phrase)
        guard case .refused(_, .targetExceedsStock) = conversation.phase else { throw Unexpected(phase: conversation.phase) }
        #expect(conversation.last == nil)
    }

    // MARK: Referring back

    @Test func correctsAndRepeatsTheLastCalculation() throws {
        var conversation = after("how much 100x amp for 10 mL")
        _ = conversation.hear("same again for twenty mils")
        #expect(try answer(conversation).request[.finalVolume] == .volume(Volume(20, .milliliters)))
        conversation = after("how much 100x amp for 10 mL", "make that eighty microliters")
        #expect(try answer(conversation).request[.finalVolume] == .volume(Volume(80, .microliters)))
    }

    @Test func thereMayBeNothingToReferTo() {
        #expect(after("no, make that eighty microliters").phase == .notice(.nothingToCorrect))
        #expect(after("repeat the last calculation for twenty mils").phase == .notice(.nothingToRepeat))
    }

    @Test func sayThatAgainChangesNothing() {
        var conversation = after("how much 100x amp for 10 mL")
        let before = conversation.phase
        #expect(conversation.hear("say that again") == .repeatAloud)
        #expect(conversation.phase == before)
    }

    // MARK: Not built

    @Test(arguments: [
        "count",
        "master mix for ten reactions"])
    func unbuiltFeaturesSaySo(phrase: String) throws {
        guard case .notAvailable = after(phrase).phase else { throw Unexpected(phase: after(phrase).phase) }
    }

    @Test func nonsenseIsRepeatedBack() {
        #expect(after("the weather is nice").phase == .notice(.notUnderstood("the weather is nice")))
    }
}
