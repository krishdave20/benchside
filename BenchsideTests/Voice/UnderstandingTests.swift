import Lexicon
import Testing

@testable import Benchside

/// Requests in the person's own words, with a scripted language model.
@MainActor @Suite struct UnderstandingTests {
    let listener = FakeListener()
    let speaker = FakeSpeaker()
    let clock = FakeClock()
    let model = FakeInterpreter()

    private let casual = "I've got ten mils of culture, what do I add of the hundred x amp"
    private let command = "how much 100x amp for 10 mL"

    private func makeFlow() throws -> VoiceFlow {
        let clock = clock
        return VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: listener, speaker: speaker,
            phrases: [], interpreter: model, wait: { await clock.wait($0) })
    }

    private func proposal(_ flow: VoiceFlow) -> Conversation.Proposal? {
        if case .proposed(let proposal) = flow.conversation.phase { proposal } else { nil }
    }

    @Test func casualWordsAreUnderstoodAndNeedAYes() async throws {
        let flow = try makeFlow()
        model.answers = [flow.conversation.parser.withDigits(casual): command]
        flow.submit(typed: casual)
        await until { proposal(flow) != nil }
        #expect(proposal(flow)?.needsYes == true)
        #expect(flow.window == nil)
        flow.confirm()
        await until { if case .answered = flow.conversation.phase { true } else { false } }
    }

    @Test func aTimerWithoutATimeIsAskedAboutWithoutTheModel() async throws {
        let flow = try makeFlow()
        flow.submit(typed: "set a timer")
        await until { if case .askingTime = flow.conversation.phase { true } else { false } }
        #expect(model.asked.isEmpty)
    }

    @Test func plainCommandsNeverReachTheModel() async throws {
        let flow = try makeFlow()
        flow.submit(typed: command)
        await until { proposal(flow) != nil }
        #expect(model.asked.isEmpty)
        #expect(proposal(flow)?.needsYes == false)
    }

    /// "Sounds good" to a read-back must not go through a model that could turn it into a yes.
    @Test func aReplyNeverReachesTheModel() async throws {
        let flow = try makeFlow()
        flow.submit(typed: "how much 100x amp")
        await until { if case .asking = flow.conversation.phase { true } else { false } }
        flow.submit(typed: "the usual please")
        await until { if case .asking(let question) = flow.conversation.phase { question.wasUnclear } else { false } }
        #expect(model.asked.isEmpty)
    }

    @Test func anInventedNumberIsNotUsed() async throws {
        let flow = try makeFlow()
        model.answers = [flow.conversation.parser.withDigits(casual): "how much 100x amp for 100 mL"]
        flow.submit(typed: casual)
        await until { model.asked.count == 1 && flow.activity == .still }
        #expect(proposal(flow)?.request[.finalVolume] != .volume(Volume(100, .milliliters)))
    }

    @Test func aSlowModelIsNotWaitedFor() async throws {
        model.isSlow = true
        let flow = try makeFlow()
        flow.submit(typed: "could somebody sort out my plates")
        await clock.fire(.understanding)
        await until { if case .notice(.notUnderstood) = flow.conversation.phase { true } else { false } }
        model.isSlow = false
    }

    /// In hands-free the model gets the words after the name, and nothing else.
    @Test func roomTalkNeverReachesTheModel() async throws {
        let flow = try makeFlow()
        model.answers = [flow.conversation.parser.withDigits(casual): command]
        flow.setHandsFree(true)
        await until { flow.activity == .waiting && listener.isOpen }
        let openings = listener.openings
        listener.hear("did you see the game last night", isFinal: true)
        await until { listener.openings > openings && listener.isOpen }
        #expect(model.asked.isEmpty)
        listener.hear("Hey Erlen \(casual)", isFinal: true)
        await until { proposal(flow) != nil }
        #expect(model.asked.count == 1)
        #expect(model.asked.first?.localizedCaseInsensitiveContains("erlen") == false)
    }

    @Test(arguments: [
        ("how much 100x amp for 10 mL", "how much 100x amp for 10 mL"),
        ("\"how much 100x amp for 10 mL.\"\nThis is because", "how much 100x amp for 10 mL"),
        ("What is 13000 rpm in g?", "What is 13000 rpm in g"),
    ])
    func readsTheModelsAnswer(answer: String, command: String) {
        #expect(InterpreterGuide.command(answer) == command)
    }

    @Test(arguments: ["none", "None.", "\"none\"", "", "\n"])
    func noneMeansNothing(answer: String) {
        #expect(InterpreterGuide.command(answer) == nil)
    }
}
