import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Talking about what is going on, with a scripted language model.
@MainActor @Suite struct ChatTests {
    let listener = FakeListener()
    let speaker = FakeSpeaker()
    let clock = FakeClock()
    let talker = FakeTalker()

    private func makeFlow(hasModel: Bool = true) throws -> VoiceFlow {
        let clock = clock
        let flow = VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: listener, speaker: speaker,
            phrases: [], talker: hasModel ? talker : nil, wait: { await clock.wait($0) })
        flow.scene = { _ in ["The gel timer has 12 minutes left."] }
        return flow
    }

    private func reply(_ flow: VoiceFlow) -> Conversation.Reply? {
        if case .done(let reply) = flow.conversation.phase { reply } else { nil }
    }

    private func type(_ text: String, _ flow: VoiceFlow) async {
        flow.submit(typed: text)
        await settle()
        await until { flow.activity == .still }
    }

    private func hear(_ text: String) async {
        let openings = listener.openings
        listener.hear(text, isFinal: true)
        await until { listener.openings > openings && listener.isOpen }
    }

    @Test func aQuestionGetsAnAnswerAndTheScene() async throws {
        let flow = try makeFlow()
        talker.answers = ["why do bacteria keep plasmids": "They come with useful tricks."]
        await type("why do bacteria keep plasmids", flow)
        #expect(reply(flow)?.text == "They come with useful tricks." && reply(flow)?.isChat == true)
        #expect(talker.scene == ["The gel timer has 12 minutes left."])
    }

    /// "Why?" needs to know what it is about, also if that was a sum.
    @Test func itRemembersWhatWasSaid() async throws {
        let flow = try makeFlow()
        talker.answers = ["why is that": "Because the stock is stronger."]
        await type("how much 100x amp for 10 mL", flow)
        await type("why is that", flow)
        #expect(talker.earlier.count == 1)
        #expect(talker.earlier.first?.said == "how much 100x amp for 10 mL")
        #expect(talker.earlier.first?.answer.contains("100 microliters") == true)
        await type("but why", flow)
        #expect(talker.earlier.last?.answer == "Because the stock is stronger.")
    }

    @Test func aCommandIsNeverAChat() async throws {
        let flow = try makeFlow()
        await type("how much 100x amp for 10 mL", flow)
        await type("set a timer for five minutes", flow)
        #expect(talker.asked.isEmpty)
    }

    @Test func anInventedNumberIsNeverSaid() async throws {
        let flow = try makeFlow()
        talker.answers = ["how hot does taq like it": "Taq loves 72 degrees. It's a cozy spot."]
        await type("how hot does taq like it", flow)
        #expect(reply(flow)?.text == Copy.text("talk.noNumber"))
    }

    @Test(arguments: [true, false])
    func dangerIsNeverLeftToTheModel(hasModel: Bool) async throws {
        let flow = try makeFlow(hasModel: hasModel)
        await type("is it okay to mix bleach with that", flow)
        #expect(reply(flow)?.text == Copy.text("talk.safety"))
        #expect(talker.asked.isEmpty)
    }

    @Test func withoutAModelItSaysItDidNotUnderstand() async throws {
        let flow = try makeFlow(hasModel: false)
        await type("why do bacteria keep plasmids", flow)
        guard case .notice(.notUnderstood) = flow.conversation.phase else { return #expect(Bool(false)) }
    }

    @Test func aSlowModelIsNotWaitedForForever() async throws {
        talker.isSlow = true
        let flow = try makeFlow()
        flow.submit(typed: "why do bacteria keep plasmids")
        await clock.fire(.talking)
        await until { reply(flow)?.text == Copy.text("talk.notSure") }
        talker.isSlow = false
    }

    /// Back and forth without the name or a tap, until the talk is for somebody else.
    @Test func aChatGoesOnByItself() async throws {
        let flow = try makeFlow()
        talker.answers = [
            "why do bacteria keep plasmids": "They come with useful tricks.", "like fighting off drugs": "That's the famous one.",
            "Maria your phone is ringing": "none",
        ]
        flow.tapTarget()
        await until { listener.isOpen }
        await hear("why do bacteria keep plasmids")
        await hear("like fighting off drugs")
        #expect(speaker.said == ["They come with useful tricks.", "That's the famous one."])
        listener.hear("Maria your phone is ringing", isFinal: true)
        await until { flow.activity == .still }
        #expect(speaker.said.count == 2)
        #expect(reply(flow)?.text == "That's the famous one.", "The answer stays on screen.")
    }

    /// After a sum, talk that is no question was for somebody else.
    @Test func roomTalkAfterAnAnswerIsLeftAlone() async throws {
        let flow = try makeFlow()
        flow.tapTarget()
        await until { listener.isOpen }
        await hear("how much 100x amp for 10 mL")
        listener.hear("the centrifuge is free now", isFinal: true)
        await until { flow.activity == .still }
        #expect(talker.asked.isEmpty && speaker.said.count == 1)
    }

    // MARK: What the answer goes through

    private func passed(_ answer: String, known: [String] = []) throws -> String? {
        TalkCheck(withDigits: IntentParser(lexicon: try LabLexicon.bundled()).withDigits).passed(answer, known: known)
    }

    @Test(arguments: [
        ("It takes 45 seconds.", nil), ("About forty-five seconds.", nil), ("Give it a minute.", nil), ("Add two mils of it.", nil), ("It joins two ends of DNA.", "It joins two ends of DNA."),
        ("Cold slows enzymes down. Use 4 degrees.", "Cold slows enzymes down."),
        ("Spin it again.", nil), ("Let it sit, then add more buffer.", nil), ("You should start over.", nil),
        ("I've set a timer for you.", nil), ("Timer started.", nil), ("I'll remind you.", nil), ("none", nil),
        ("Keep an eye on it.", "Keep an eye on it."), ("That's one rough gel.", "That's one rough gel."),
    ] as [(String, String?)])
    func dropsWhatItCannotKnow(answer: String, left: String?) throws {
        #expect(try passed(answer) == left)
    }

    @Test func numbersItWasGivenMayBeSaid() throws {
        let known = ["The gel timer has 12 minutes left.", "The step after that: Spin at full speed for 10 minutes."]
        #expect(try passed("Twelve minutes on the gel.", known: known) == "Twelve minutes on the gel.")
        #expect(try passed("Spin at full speed for 10 minutes.", known: known) == "Spin at full speed for 10 minutes.")
        #expect(try passed("Spin for 15 minutes.", known: known) == nil)
    }

    /// The examples set the tone, so they have to pass the same check.
    @Test(arguments: [true, false]) func theExamplesPassTheCheck(isFunny: Bool) throws {
        for turn in TalkGuide.examples(isFunny: isFunny) where turn.answer != "none" {
            #expect(try passed(turn.answer, known: [turn.said]) == turn.answer)
        }
    }

    @Test func theBookGivesTheChatItsNumbers() throws {
        let book = try #require(BundledBook.shared)
        #expect(BookTalk(book: book).answer(LookUp(subject: "EDTA", wanted: nil)).spoken.isEmpty == false)
    }
}
