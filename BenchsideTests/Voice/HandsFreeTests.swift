import Foundation
import Lexicon
import Testing

@testable import Benchside

/// A session without touching the phone, with a scripted microphone and hand-operated clocks.
@MainActor @Suite struct HandsFreeTests {
    let listener = FakeListener()
    let speaker = FakeSpeaker()
    let clock = FakeClock()

    private func makeFlow() throws -> VoiceFlow {
        let clock = clock
        return VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: listener, speaker: speaker,
            phrases: ["amp"], wait: { await clock.wait($0) })
    }

    private let phrase = "how much 100x amp for 10 mL"

    private func isAnswered(_ flow: VoiceFlow) -> Bool {
        if case .answered = flow.conversation.phase { true } else { false }
    }

    private func isProposed(_ flow: VoiceFlow) -> Bool {
        if case .proposed = flow.conversation.phase { true } else { false }
    }

    private func startWaiting(_ flow: VoiceFlow) async {
        flow.setHandsFree(true)
        await until { flow.activity == .waiting && listener.isOpen }
    }

    /// Hears `text`, then waits for the microphone to open again.
    private func hear(_ text: String) async {
        let openings = listener.openings
        listener.hear(text, isFinal: true)
        await until { listener.openings > openings && listener.isOpen }
    }

    @Test func aWholeCalculationWithoutATap() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        await hear("Hey Benchside \(phrase)")
        #expect(isProposed(flow))
        #expect(speaker.said.last?.hasSuffix(Copy.text("confirm.yesOrNo")) == true)
        // The yes needs no name, because the app has just asked.
        await hear("yes")
        #expect(isAnswered(flow))
        #expect(speaker.said.last?.contains("100 microliters") == true)
        #expect(flow.activity == .waiting)
        await hear("hey bench side same again for 20 mL")
        #expect(isProposed(flow))
    }

    @Test func silenceIsNeverAYes() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        await hear("Hey Benchside \(phrase)")
        #expect(flow.window == nil)
        await clock.fire(.noSpeech)
        await until { flow.activity == .waiting && listener.isOpen }
        #expect(isProposed(flow))
        #expect(!clock.isWaiting(.sayNo))
        // It can still be answered later, by name.
        await hear("Hey Benchside yes")
        #expect(isAnswered(flow))
    }

    @Test func otherTalkIsNotShownOrActedOn() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        listener.hear("is the centrifuge free", isFinal: false)
        await settle()
        #expect(flow.activity == .waiting)
        await hear(phrase)
        await settle()
        #expect(flow.activity == .waiting)
        #expect(flow.conversation.phase == .idle)
        #expect(speaker.said.isEmpty)
    }

    @Test func theNameAloneAsksForTheCommand() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        await hear("Hey Benchside")
        #expect(speaker.said == [Copy.text("handsFree.goAhead")])
        #expect(flow.activity == .listening(""))
        await hear(phrase)
        #expect(isProposed(flow))
    }

    @Test func aPauseEndsTheCommand() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        listener.hear("hey benchside how much", isFinal: false)
        await until { flow.activity == .listening("how much") }
        await clock.fire(.silence)
        await until { listener.isFinishing }
        await hear("hey benchside \(phrase)")
        #expect(isProposed(flow))
    }

    /// The recognizer stops after about a minute, so waiting has to start over by itself.
    @Test func waitingOutlastsTheRecognizer() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        for _ in 0..<5 {
            let openings = listener.openings
            await clock.fire(.longest)
            await until { listener.openings == openings + 1 && listener.isOpen }
        }
        #expect(flow.activity == .waiting)
        #expect(flow.problem == nil)
    }

    @Test func aMicrophoneThatKeepsFailingIsReported() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        for _ in 0..<2 {
            let openings = listener.openings
            listener.fail(.stopped)
            await clock.fire(.reopen)
            await until { listener.openings == openings + 1 }
        }
        listener.fail(.stopped)
        await until { flow.problem == .stopped && flow.activity == .still }
        await settle()
        #expect(!listener.isOpen)
        // A tap starts it again.
        flow.tapTarget()
        await until { listener.isOpen }
        await clock.fire(.noSpeech)
        await until { flow.activity == .waiting }
    }

    @Test func turningItOffClosesTheMicrophone() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        flow.setHandsFree(false)
        await settle()
        #expect(flow.activity == .still)
        #expect(!listener.isOpen)
    }

    @Test func leavingTheScreenClosesTheMicrophoneUntilItIsBack() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        flow.leaveScreen()
        await settle()
        #expect(!listener.isOpen)
        flow.returnToScreen(handsFree: true)
        await until { flow.activity == .waiting && listener.isOpen }
    }

    @Test func itIsOffUntilChosen() async throws {
        let flow = try makeFlow()
        flow.returnToScreen(handsFree: false)
        await settle()
        #expect(!flow.isHandsFree)
        #expect(listener.openings == 0 && listener.preparations == 0)
    }

    @Test func permissionIsExplainedFirstAndCanBeDeclined() async throws {
        let flow = try makeFlow()
        listener.hasToAskPermission = true
        flow.setHandsFree(true)
        await settle()
        #expect(flow.showsPermissionIntro)
        #expect(listener.preparations == 0)
        flow.declinePermissionIntro()
        #expect(!flow.isHandsFree)
        flow.setHandsFree(true)
        flow.acceptPermissionIntro()
        await until { flow.activity == .waiting && listener.isOpen }
    }

    @Test func theButtonsStillWork() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        await hear("Hey Benchside \(phrase)")
        flow.confirm()
        await until { isAnswered(flow) && flow.activity == .waiting }
        #expect(flow.isHandsFree)
        flow.submit(typed: phrase)
        await until { isProposed(flow) }
        flow.reject()
        await until { if case .asking = flow.conversation.phase { true } else { false } }
        #expect(flow.isHandsFree)
    }

    /// A tap is the person holding the phone, so the short way still works.
    @Test func aTappedCommandKeepsTheTimeToSayNo() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        flow.tapTarget()
        await until { flow.activity == .listening("") }
        await hear(phrase)
        #expect(flow.window != nil)
        await clock.fire(.sayNo)
        await until { isAnswered(flow) }
    }
}
