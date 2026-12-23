import Foundation
import Lexicon
import Testing

@testable import Benchside

/// He asks something back, and the answer has to arrive whatever the microphone does in between.
@MainActor @Suite struct AnswerTests {
    let listener = FakeListener()
    let speaker = FakeSpeaker()
    let clock = FakeClock()

    private func makeFlow() throws -> VoiceFlow {
        let clock = clock
        return VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: listener, speaker: speaker,
            phrases: ["amp"], wait: { await clock.wait($0) })
    }

    /// "How strong is the stock?" has been asked, and the microphone is open for the answer.
    private func ask(_ flow: VoiceFlow, _ words: String = "how much amp") async {
        flow.tapTarget()
        await until { listener.isOpen }
        let openings = listener.openings
        listener.hear(words, isFinal: true)
        await until { listener.openings > openings && listener.isOpen }
        await settle()
    }

    private func isAsking(_ flow: VoiceFlow, _ field: Field) -> Bool {
        if case .asking(let question) = flow.conversation.phase { question.kind == .missing(.field(field)) } else { false }
    }

    @Test func aMicrophoneThatStopsIsOpenedAgain() async throws {
        let flow = try makeFlow()
        await ask(flow)
        #expect(isAsking(flow, .stockConcentration), "\(flow.conversation.phase)")
        for _ in 0..<2 {
            let openings = listener.openings
            listener.fail(.stopped)
            await settle()
            await clock.fire(.reopen)
            await until { listener.openings > openings && listener.isOpen }
        }
        #expect(flow.problem == nil)
        listener.hear("100x", isFinal: true)
        await until { isAsking(flow, .finalVolume) }
    }

    @Test func aMicrophoneThatKeepsStoppingSaysSo() async throws {
        let flow = try makeFlow()
        await ask(flow)
        listener.fail(.stopped)
        for _ in 0..<2 {
            let openings = listener.openings
            await settle()
            await clock.fire(.reopen)
            await until { listener.openings > openings && listener.isOpen }
            listener.fail(.stopped)
        }
        await until { flow.problem == .stopped }
        #expect(isAsking(flow, .stockConcentration), "the question stays")
    }

    @Test func thereIsASecondWaitForAnAnswer() async throws {
        let flow = try makeFlow()
        await ask(flow)
        let openings = listener.openings
        await clock.fire(.noSpeech)
        await until { listener.openings > openings && listener.isOpen }
        listener.hear("100x", isFinal: true)
        await until { isAsking(flow, .finalVolume) }
    }

    @Test func theGuessThatAnswersWins() async throws {
        let flow = try makeFlow()
        await ask(flow)
        listener.hear("a hundred eggs", isFinal: true, hearings: [["a hundred eggs", "100 x"], ["hunted ex"]])
        await until { isAsking(flow, .finalVolume) }
    }

    @Test func fifteenOrFiftyIsReadBack() async throws {
        let flow = try makeFlow()
        await ask(flow, "how much 100x amp")
        #expect(isAsking(flow, .finalVolume), "\(flow.conversation.phase)")
        listener.hear("15 mL", isFinal: true, hearings: [["15 mL"], ["50 mL"]])
        await until { if case .proposed = flow.conversation.phase { true } else { false } }
    }

    @Test func aLateAnswerNeedsNoName() async throws {
        let flow = try makeFlow()
        flow.setHandsFree(true)
        await until { flow.activity == .waiting && listener.isOpen }
        var openings = listener.openings
        listener.hear("Hey Erlen how much 100x amp", isFinal: true)
        await until { listener.openings > openings && listener.isOpen }
        // Two quiet waits, and then only the name counts, apart from the answer.
        openings = listener.openings
        await settle()
        await clock.fire(.noSpeech)
        await until { listener.openings > openings && listener.isOpen }
        await settle()
        await clock.fire(.noSpeech)
        await until { flow.activity == .waiting && listener.isOpen }
        listener.hear("did you see the game", isFinal: false)
        await settle()
        #expect(flow.activity == .waiting)
        listener.hear("10 mL", isFinal: true)
        await until { if case .answered = flow.conversation.phase { true } else { false } }
    }
}
