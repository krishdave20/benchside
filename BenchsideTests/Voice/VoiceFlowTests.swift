import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Drives the whole exchange with a scripted microphone and hand-operated clocks.
@MainActor @Suite struct VoiceFlowTests {
    let listener = FakeListener()
    let speaker = FakeSpeaker()
    let clock = FakeClock()

    private func makeFlow(alwaysNeedsYes: Bool = false) throws -> VoiceFlow {
        let clock = clock
        return VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: listener, speaker: speaker,
            phrases: ["amp"], alwaysNeedsYes: { alwaysNeedsYes }, wait: { await clock.wait($0) })
    }

    private let phrase = "how much 100x amp for 10 mL"

    private func isAnswered(_ flow: VoiceFlow) -> Bool {
        if case .answered = flow.conversation.phase { true } else { false }
    }

    private func isProposed(_ flow: VoiceFlow) -> Bool {
        if case .proposed = flow.conversation.phase { true } else { false }
    }

    /// Taps, says `phrase` and waits until the read-back is over and the app listens for a "no".
    private func readBack(_ flow: VoiceFlow) async {
        flow.tapTarget()
        await until { listener.isOpen }
        listener.hear(phrase, isFinal: true)
        await until { listener.openings == 2 }
    }

    @Test func silenceAfterAReadBackGoesAhead() async throws {
        let flow = try makeFlow()
        await readBack(flow)
        #expect(!isAnswered(flow))
        #expect(speaker.said.first?.contains("100 X") == true)
        #expect(speaker.said.first?.hasSuffix(Copy.text("confirm.sayNo")) == true)
        await clock.fire(.sayNo)
        await until { isAnswered(flow) && flow.activity == .still }
        #expect(speaker.said.last?.contains("100 microliters") == true)
        #expect(listener.phrases == ["amp"])
    }

    @Test func theFirstSoundOfAReplyStopsTheClock() async throws {
        let flow = try makeFlow()
        await readBack(flow)
        await until { clock.isWaiting(.sayNo) }
        listener.hear("n", isFinal: false)
        await until { flow.window == nil }
        await clock.fire(.sayNo)
        await settle()
        #expect(isProposed(flow))
        listener.hear("no", isFinal: true)
        await until { if case .asking = flow.conversation.phase { true } else { false } }
        #expect(!isAnswered(flow))
    }

    @Test func aBrokenMicrophoneIsNotAYes() async throws {
        let flow = try makeFlow()
        await readBack(flow)
        await until { clock.isWaiting(.sayNo) }
        listener.fail(.stopped)
        await until { flow.problem == .stopped }
        await clock.fire(.sayNo)
        await settle()
        #expect(isProposed(flow))
        flow.confirm()
        await until { isAnswered(flow) }
    }

    @Test func cuttingOffTheReadBackMeansItNeedsAYes() async throws {
        let flow = try makeFlow()
        speaker.isSlow = true
        flow.tapTarget()
        await until { listener.isOpen }
        listener.hear(phrase, isFinal: true)
        await until { flow.activity == .speaking }
        flow.tapTarget()
        await until { listener.openings == 2 }
        #expect(flow.window == nil)
        await settle()
        #expect(!clock.isWaiting(.sayNo))
        #expect(isProposed(flow))
    }

    @Test func leavingTheScreenStopsEverything() async throws {
        let flow = try makeFlow()
        await readBack(flow)
        await until { clock.isWaiting(.sayNo) }
        flow.leaveScreen()
        await clock.fire(.sayNo)
        await settle()
        #expect(isProposed(flow))
        #expect(flow.activity == .still)
        #expect(!listener.isOpen)
    }

    @Test func voiceOverAlwaysNeedsAYes() async throws {
        let flow = try makeFlow(alwaysNeedsYes: true)
        await readBack(flow)
        #expect(flow.window == nil)
        #expect(speaker.said.first?.hasSuffix(Copy.text("confirm.yesOrNo")) == true)
    }

    @Test func nothingSaidIsReported() async throws {
        let flow = try makeFlow()
        flow.tapTarget()
        await until { listener.isOpen }
        await clock.fire(.noSpeech)
        await until { flow.problem == .noSpeech }
        #expect(flow.activity == .still)
    }

    @Test func aPauseEndsThePhrase() async throws {
        let flow = try makeFlow()
        flow.tapTarget()
        await until { listener.isOpen }
        listener.hear("how much 100x amp", isFinal: false)
        await until { flow.activity == .listening("how much 100x amp") }
        await clock.fire(.silence)
        await until { listener.isFinishing }
        listener.hear(phrase, isFinal: true)
        await until { isProposed(flow) }
    }

    @Test(arguments: ListenProblem.allCases) func problemsStopListening(problem: ListenProblem) async throws {
        let flow = try makeFlow()
        listener.problem = problem
        flow.tapTarget()
        await until { flow.problem == problem }
        #expect(listener.openings == 0)
        #expect(flow.activity == .still)
    }

    @Test func permissionIsExplainedFirst() async throws {
        let flow = try makeFlow()
        listener.hasToAskPermission = true
        flow.tapTarget()
        #expect(flow.showsPermissionIntro)
        await settle()
        #expect(listener.preparations == 0)
        flow.acceptPermissionIntro()
        await until { listener.isOpen }
    }

    @Test func typingIsSilentAndNeverOpensTheMicrophone() async throws {
        let flow = try makeFlow()
        flow.submit(typed: phrase)
        await until { flow.window != nil }
        await clock.fire(.sayNo)
        await until { isAnswered(flow) }
        #expect(speaker.said.isEmpty)
        #expect(listener.openings == 0 && listener.preparations == 0)
    }

    @Test func startingToTypeStopsTheClock() async throws {
        let flow = try makeFlow()
        flow.submit(typed: phrase)
        await until { clock.isWaiting(.sayNo) }
        flow.typingStarted()
        await clock.fire(.sayNo)
        await settle()
        #expect(isProposed(flow))
    }

    @Test func backgroundTalkDoesNotKeepTheMicrophoneOpen() async throws {
        let flow = try makeFlow()
        await readBack(flow)
        for opening in 2...4 {
            await until { listener.openings == opening && listener.isOpen }
            listener.hear("is the centrifuge free", isFinal: true)
        }
        await until { flow.activity == .still && !listener.isOpen }
        await settle()
        #expect(listener.openings == 4)
        #expect(isProposed(flow))
    }
}
