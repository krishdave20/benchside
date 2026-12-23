import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Drives the whole exchange with a scripted microphone and hand-operated clocks.
@MainActor @Suite struct VoiceFlowTests {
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

    /// Taps, says something two recognizers heard differently, and waits for the question to be over.
    private func readBack(_ flow: VoiceFlow) async {
        flow.tapTarget()
        await until { listener.isOpen }
        listener.hear(phrase, isFinal: true, hearings: [[phrase], ["how much 100x amp"]])
        await until { listener.openings == 2 }
    }

    @Test func aClearRequestIsAnsweredWithoutAQuestion() async throws {
        let flow = try makeFlow()
        flow.tapTarget()
        await until { listener.isOpen }
        #expect(listener.phrases == ["amp"])
        listener.hear(phrase, isFinal: true)
        await until { isAnswered(flow) && listener.openings == 2 }
        #expect(speaker.said.count == 1)
        #expect(speaker.said.first?.contains("100 microliters") == true)
        #expect(speaker.said.first?.contains("10 milliliters") == true)
    }

    /// "No, twenty" right after the answer, without a tap and without the name.
    @Test func theNextThingCanBeSaidRightAway() async throws {
        let flow = try makeFlow()
        flow.tapTarget()
        await until { listener.isOpen }
        listener.hear(phrase, isFinal: true)
        await until { listener.openings == 2 && listener.isOpen }
        listener.hear("no, make that twenty mils", isFinal: true)
        await until { listener.openings == 3 && listener.isOpen }
        #expect(speaker.said.last?.contains("200 microliters") == true)
        // Somebody else talks. The answer stays, and nothing is said about it.
        let said = speaker.said.count
        listener.hear("is the centrifuge free", isFinal: true)
        await until { flow.activity == .still }
        #expect(isAnswered(flow) && speaker.said.count == said && flow.problem == nil)
    }

    @Test func nobodyHasToSayAnythingAfterAnAnswer() async throws {
        let flow = try makeFlow()
        flow.tapTarget()
        await until { listener.isOpen }
        listener.hear(phrase, isFinal: true)
        await until { listener.openings == 2 }
        await settle()
        await clock.fire(.followUp)
        await until { flow.activity == .still }
        #expect(isAnswered(flow) && flow.problem == nil)
    }

    /// The two recognizers rarely write a short word the same way.
    @Test(arguments: [
        [["yes"], ["yeah"]], [["yes"], ["yet"]], [["guess", "yes"], ["yes"]], [["Yes."]], [["yeah sure"], ["sure"]],
        [["okay"], ["OK"]], [["yes please"], ["yes, please"]],
    ])
    func aYesIsAYes(hearings: [[String]]) async throws {
        let flow = try makeFlow()
        await readBack(flow)
        #expect(isProposed(flow))
        #expect(listener.phrases.contains("yes"))
        listener.hear(hearings[0][0], isFinal: true, hearings: hearings)
        await until { isAnswered(flow) }
    }

    @Test(arguments: [[["no"], ["know"]], [["nope"], ["note"]], [["no no"], ["no"]], [["that's not right"], ["that's not right"]]])
    func aNoIsANo(hearings: [[String]]) async throws {
        let flow = try makeFlow()
        await readBack(flow)
        listener.hear(hearings[0][0], isFinal: true, hearings: hearings)
        await until { if case .asking = flow.conversation.phase { true } else { false } }
    }

    @Test(arguments: [[["yes"], ["no"]], [["yes"], ["how much 100x amp for 20"]]])
    func aContradictionIsAskedAgain(hearings: [[String]]) async throws {
        let flow = try makeFlow()
        await readBack(flow)
        listener.hear(hearings[0][0], isFinal: true, hearings: hearings)
        await until { listener.openings == 3 }
        #expect(!isAnswered(flow))
    }

    @Test func silenceIsNeverAYes() async throws {
        let flow = try makeFlow()
        await readBack(flow)
        await silence()
        await clock.fire(.noSpeech)
        await until { flow.activity == .still }
        #expect(isProposed(flow))
        flow.confirm()
        await until { isAnswered(flow) }
    }

    @Test func aBrokenMicrophoneIsNotAYes() async throws {
        let flow = try makeFlow()
        await readBack(flow)
        for _ in 0..<2 {
            let openings = listener.openings
            listener.fail(.stopped)
            await settle()
            await clock.fire(.reopen)
            await until { listener.openings > openings && listener.isOpen }
        }
        listener.fail(.stopped)
        await until { flow.problem == .stopped }
        #expect(isProposed(flow))
    }

    /// Nothing is said for one wait, and the microphone opens for a second one.
    private func silence() async {
        let openings = listener.openings
        await settle()
        await clock.fire(.noSpeech)
        await until { listener.openings > openings && listener.isOpen }
        await settle()
    }

    @Test func leavingTheScreenStopsEverything() async throws {
        let flow = try makeFlow()
        await readBack(flow)
        flow.leaveScreen()
        await settle()
        #expect(isProposed(flow))
        #expect(flow.activity == .still)
        #expect(!listener.isOpen)
    }

    /// What the screenshot showed: one sentence, written twice by one of the two.
    @Test func aSentenceWrittenTwiceIsOneSentence() async throws {
        let flow = try makeFlow()
        flow.tapTarget()
        await until { listener.isOpen }
        listener.hear("x", isFinal: true, hearings: [["Cancel my pcr timer Cancel my pcr timer"], ["Cancel my PCR timer"]])
        await until { listener.openings == 2 }
        #expect(!flow.conversation.isWaiting)
        #expect(Echo.removed(from: "next next") == "next next")
        #expect(Echo.removed(from: "add ten mils") == "add ten mils")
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
        await until { isAnswered(flow) }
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
        await until { isAnswered(flow) }
        await settle()
        #expect(speaker.said.isEmpty)
        #expect(listener.openings == 0 && listener.preparations == 0)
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
