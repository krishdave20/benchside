import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Two recognizers heard two different things, and the person says which.
@MainActor @Suite struct ChoosingTests {
    private let listener = FakeListener()
    private let speaker = FakeSpeaker()
    private let clock = FakeClock()
    private let flow: VoiceFlow
    private let done = Done()

    private final class Done { var intents: [Intent] = [] }

    init() throws {
        let clock = clock
        flow = VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: listener, speaker: speaker, phrases: [],
            wait: { await clock.wait($0) })
        flow.carryOut = { [done] in
            done.intents.append($0)
            return .init("Done.")
        }
    }

    private let nineteen = "Set a 19 second timer for the heat shock"
    private let ninety = "Set a 90 second timer for the heat shock."

    private var options: [String] {
        if case .choosing(let readings) = flow.conversation.phase { readings.options } else { [] }
    }

    private func hear(_ first: String, _ second: String) async {
        await until { listener.isOpen }
        let openings = listener.openings
        listener.hear(first, isFinal: true, hearings: [[first], [second]])
        await until { listener.openings > openings && listener.isOpen }
    }

    /// The last thing said, after which the microphone may stay closed.
    private func answer(_ first: String, _ second: String? = nil) async {
        await until { listener.isOpen }
        listener.hear(first, isFinal: true, hearings: [[first], [second ?? first]])
        await settle()
    }

    private func timer(_ seconds: Double) -> [Intent] {
        [.startNamedTimer(name: "heat shock", duration: TimeSpan(seconds, .seconds))]
    }

    @Test func bothAreReadOutAndNothingHappensYet() async {
        flow.tapTarget()
        await hear(nineteen, ninety)
        #expect(options.count == 2 && options[0].contains("19") && options[1].contains("90"))
        #expect(speaker.said.last?.contains("19") == true && speaker.said.last?.contains("90") == true)
        #expect(done.intents.isEmpty)
    }

    @Test(arguments: [("the second one", 90.0), ("two", 90), ("to", 90), ("the first", 19), ("one", 19), ("no, the second", 90)])
    func aPositionPicksOne(words: String, seconds: Double) async {
        flow.tapTarget()
        await hear(nineteen, ninety)
        await answer(words)
        #expect(done.intents == timer(seconds))
    }

    /// The number is what was mixed up in the first place.
    @Test(arguments: ["ninety seconds", "19", "yes", "maybe"])
    func aNumberOrAYesPicksNothing(words: String) async {
        flow.tapTarget()
        await hear(nineteen, ninety)
        await answer(words)
        #expect(done.intents.isEmpty)
        #expect(options.count == 2)
    }

    @Test func aTapPicksOneAndNeitherAsksAgain() async {
        flow.tapTarget()
        await hear(nineteen, ninety)
        flow.choose(1)
        await settle()
        #expect(done.intents == timer(90))
        flow.tapTarget()
        await hear(nineteen, ninety)
        flow.reject()
        await settle()
        #expect(flow.conversation.phase == .notice(.sayAgain([])) && done.intents.count == 1)
    }

    @Test func wordsPickOneIfTheyFitOnlyOne() {
        let options = ["Stop the timer", "Stop the gel timer"]
        #expect(Conversation.choice(in: "the gel timer", from: options) == 1)
        #expect(Conversation.choice(in: "the timer", from: options) == nil)
        #expect(Conversation.choice(in: "the third one", from: options) == nil)
    }

    @Test func calledByNameAPickIsTheYes() async {
        flow.setHandsFree(true)
        await until { flow.activity == .waiting && listener.isOpen }
        await hear("Hey Erlen, \(nineteen)", "Hey Erlen, \(ninety)")
        #expect(options.count == 2)
        await answer("the second one", "the 2nd one")
        #expect(done.intents == timer(90))
    }

    /// The numbers still have to be read back before anything is recorded.
    @Test func aPickedCalculationIsReadBack() async {
        flow.tapTarget()
        await hear("how much 100x amp for 15 mL", "how much 100x amp for 50 mL")
        await hear("the second one", "the second one")
        guard case .proposed(let proposal) = flow.conversation.phase else { return #expect(Bool(false), "not read back") }
        #expect(proposal.request[.finalVolume] == .volume(Volume(50, .milliliters)))
    }

    @Test func withOnlyOneThatMakesSenseItAsksYesOrNo() async {
        flow.tapTarget()
        await hear("start a ten minute timer", "star a tent min it")
        #expect(options.isEmpty && done.intents.isEmpty)
        guard case .suggested = flow.conversation.phase else { return #expect(Bool(false), "not asked") }
    }
}
