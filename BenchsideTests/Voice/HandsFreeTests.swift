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

    /// Two recognizers do not agree on the volume, so he asks.
    private func ask() async {
        let openings = listener.openings
        listener.hear("Hey Erlen \(phrase)", isFinal: true, hearings: [["Hey Erlen \(phrase)"], ["Hey Erlen how much 100x amp"]])
        await until { listener.openings > openings && listener.isOpen }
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
        await hear("Hey Erlen \(phrase)")
        #expect(isAnswered(flow))
        #expect(speaker.said.last?.contains("100 microliters") == true)
        // The next one needs no name for a moment.
        #expect(flow.activity == .listening(""))
        await hear("same again for 20 mL")
        #expect(speaker.said.last?.contains("200 microliters") == true)
        await settle()
        await clock.fire(.followUp)
        await until { flow.activity == .waiting && listener.isOpen }
    }

    /// The microphone of another tab, with hands-free on from the Bench page.
    private func talkOnce(_ flow: VoiceFlow) async {
        await startWaiting(flow)
        flow.leaveScreen()
        flow.isForOneExchange = true
        flow.enter(.bench, handsFree: false)
        flow.tapTarget()
        // The view that listens appears a moment later, with what was saved.
        flow.enter(.bench, handsFree: true)
        await until { flow.activity == .listening("") && listener.isOpen }
    }

    @Test func oneExchangeOnAnotherTabClosesTheMicrophone() async throws {
        let flow = try makeFlow()
        await talkOnce(flow)
        await hear(phrase)
        await settle()
        await clock.fire(.followUp)
        await until { isAnswered(flow) && flow.activity == .still }
        await settle()
        #expect(!listener.isOpen)
        #expect(isAnswered(flow), "the reply stays")
        #expect(flow.isHandsFree)
        // Back on the Bench page.
        flow.isForOneExchange = false
        flow.resumeWaiting()
        await until { flow.activity == .waiting && listener.isOpen }
    }

    @Test func stepsOpenedFromAnotherTabListenOnlyWhileTheyAreThere() async throws {
        let flow = try makeFlow()
        await talkOnce(flow)
        flow.cancel()
        await until { flow.activity == .still }
        flow.enter(.steps, handsFree: true)
        await until { flow.activity == .waiting && listener.isOpen }
        flow.leave(.steps)
        await settle()
        #expect(!listener.isOpen)
        #expect(flow.activity == .still)
    }

    @Test func aLateYesNeedsNoName() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        await ask()
        #expect(isProposed(flow))
        // Nobody answers, twice.
        let openings = listener.openings
        await settle()
        await clock.fire(.noSpeech)
        await until { listener.openings > openings && listener.isOpen }
        await settle()
        await clock.fire(.noSpeech)
        await until { flow.activity == .waiting && listener.isOpen }
        #expect(isProposed(flow))
        // A longer sentence that starts the same way was meant for somebody else.
        listener.hear("yes", isFinal: false)
        await until { flow.activity == .listening("yes") }
        listener.hear("yes the centrifuge is free", isFinal: false)
        await until { flow.activity == .waiting }
        await hear("yes the centrifuge is free")
        #expect(isProposed(flow))
        await hear("yeah")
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
        await hear("Hey Erlen")
        #expect(speaker.said == [Copy.text("handsFree.goAhead")])
        #expect(flow.activity == .listening(""))
        await hear(phrase)
        #expect(isAnswered(flow))
    }

    @Test func aPauseEndsTheCommand() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        listener.hear("hey erlen how much", isFinal: false)
        await until { flow.activity == .listening("how much") }
        await clock.fire(.silence)
        await until { listener.isFinishing }
        await hear("hey erlen \(phrase)")
        #expect(isAnswered(flow))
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
        await ask()
        flow.confirm()
        await until { isAnswered(flow) && listener.isOpen }
        #expect(flow.isHandsFree)
        await settle()
        await clock.fire(.followUp)
        flow.reject()
        await until { if case .asking = flow.conversation.phase { true } else { false } }
        #expect(flow.isHandsFree)
    }

    @Test func muteClosesTheMicrophoneUntilItIsUndone() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        flow.setMuted(true)
        #expect(flow.activity == .still)
        #expect(!listener.isOpen)
        #expect(flow.isHandsFree)
        let openings = listener.openings
        // Coming back to the app or typing must not undo it.
        flow.returnToScreen(handsFree: true)
        flow.submit(typed: phrase)
        await until { isAnswered(flow) }
        await settle()
        #expect(listener.openings == openings)
        flow.cancel()
        await settle()
        flow.setMuted(false)
        await until { flow.activity == .waiting && listener.isOpen }
    }

    /// Muted in the moment it was turned on. It must not say "One moment" for the rest of the session.
    @Test func muteBeforeItBeganStaysMuted() async throws {
        let flow = try makeFlow()
        flow.setHandsFree(true)
        flow.setMuted(true)
        await settle()
        #expect(flow.activity == .still)
        #expect(EarState(flow) == .muted)
        #expect(!listener.isOpen)
    }

    @Test func muteStopsAnExchangeAtOnce() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        await ask()
        flow.setMuted(true)
        #expect(!listener.isOpen)
        #expect(flow.activity == .still)
        let openings = listener.openings
        // It is still on screen, and a button answers it without opening the microphone.
        #expect(isProposed(flow))
        flow.reject()
        await settle()
        #expect(listener.openings == openings)
    }

    @Test func aHoldKeepsTheMicrophoneOffAndLeavesMuteAlone() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        flow.setHeld(true)
        let openings = listener.openings
        flow.returnToScreen(handsFree: true)
        flow.resumeWaiting()
        await settle()
        #expect(listener.openings == openings)
        flow.setMuted(true)
        flow.setHeld(false)
        await settle()
        #expect(listener.openings == openings)
        flow.setMuted(false)
        await until { flow.activity == .waiting && listener.isOpen }
    }

    /// The end of a phone call must not turn the microphone on where nobody can see it.
    @Test func staysOffWhileTheScreenIsAway() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        flow.leaveScreen()
        let openings = listener.openings
        flow.resumeWaiting()
        await settle()
        #expect(listener.openings == openings)
        flow.returnToScreen(handsFree: true)
        await until { flow.activity == .waiting && listener.isOpen }
    }

    @Test func waitsAgainOnceTheMicrophoneIsBack() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        for _ in 0..<2 {
            let openings = listener.openings
            listener.fail(.stopped)
            await clock.fire(.reopen)
            await until { listener.openings == openings + 1 }
        }
        listener.fail(.stopped)
        await until { flow.activity == .still }
        #expect(flow.problem == .stopped)
        flow.resumeWaiting()
        await until { flow.activity == .waiting && listener.isOpen }
        #expect(flow.problem == nil)
    }

    /// An hour of talk that never says the name leaves nothing behind.
    @Test func waitsForHoursAndKeepsNothing() async throws {
        let flow = try makeFlow()
        await startWaiting(flow)
        for _ in 0..<70 { await hear("did you see the gel from yesterday") }
        #expect(flow.activity == .waiting)
        #expect(flow.conversation.phase == .idle)
        #expect(speaker.said.isEmpty)
        await hear("Hey Erlen \(phrase)")
        #expect(isAnswered(flow))
    }
}
