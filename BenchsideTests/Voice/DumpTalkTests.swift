import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Long, slow and overheard brain dumps, through a scripted microphone.
@MainActor @Suite struct DumpTalkTests {
    private let listener = FakeListener()
    private let clock = FakeClock()
    private let flow: VoiceFlow
    private let saved = Saved()

    private final class Saved { var jots: [String] = [] }

    init() throws {
        let clock = clock
        flow = VoiceFlow(
            parser: IntentParser(lexicon: try LabLexicon.bundled()), listener: listener, speaker: FakeSpeaker(),
            phrases: [], wait: { await clock.wait($0) })
        flow.carryOut = { [saved] intent in
            guard case .jot(_, let words) = intent else { return nil }
            saved.jots.append(words)
            return .init("Saved.")
        }
    }

    private var reply: String? { if case .done(let reply) = flow.conversation.phase { reply.text } else { nil } }

    private func open() async { await until { listener.isOpen } }

    /// Hears `text`, then waits for the microphone to open again.
    private func hear(_ text: String) async {
        let openings = listener.openings
        listener.hear(text, isFinal: true)
        await until { listener.openings > openings && listener.isOpen }
    }

    private func startWaiting() async {
        flow.setHandsFree(true)
        await until { flow.activity == .waiting && listener.isOpen }
    }

    @Test func aLongDumpGoesOnPastTheLimit() async {
        flow.tapTarget()
        await open()
        listener.hear("brain dump, order tips", isFinal: false)
        await until { flow.activity == .listening("brain dump, order tips") }
        await settle()
        await clock.fire(.longest)
        await until { listener.isFinishing }
        await hear("brain dump, order tips")
        listener.hear("and call the vendor", isFinal: false)
        await until { flow.activity == .listening("brain dump, order tips and call the vendor") }
        await settle()
        await clock.fire(.thinking)
        await until { listener.isFinishing }
        listener.hear("and call the vendor", isFinal: true)
        await until { !saved.jots.isEmpty }
        #expect(saved.jots == ["order tips and call the vendor"])
        #expect(reply?.contains(Copy.text("said.dump.seams")) == true)
    }

    @Test func aPauseToThinkEndsAShortDumpWithoutAWarning() async {
        flow.tapTarget()
        await open()
        listener.hear("brain dump, order tips", isFinal: false)
        await until { flow.activity == .listening("brain dump, order tips") }
        #expect(!clock.isWaiting(.silence))
        await settle()
        await clock.fire(.thinking)
        await until { listener.isFinishing }
        listener.hear("brain dump, order tips", isFinal: true)
        await until { !saved.jots.isEmpty }
        #expect(saved.jots == ["order tips"] && reply == "Saved.")
    }

    @Test func aBrokenMicrophoneKeepsWhatWasSaidAndSaysSo() async {
        flow.tapTarget()
        await open()
        listener.hear("brain dump, order tips", isFinal: false)
        await until { flow.activity == .listening("brain dump, order tips") }
        listener.fail(.stopped)
        await until { !saved.jots.isEmpty }
        #expect(saved.jots == ["order tips"])
        #expect(reply?.contains(Copy.text("said.dump.ending")) == true)
    }

    @Test func calledByNameItHasTimeAndWaitsForAYes() async {
        await startWaiting()
        listener.hear("hey erlen brain dump, order tips", isFinal: false)
        await until { flow.activity == .listening("brain dump, order tips") }
        #expect(!clock.isWaiting(.silence), "the pause to think counts here too")
        await settle()
        await clock.fire(.longest)
        await until { listener.isFinishing }
        await hear("hey erlen brain dump, order tips")
        listener.hear("and call the vendor", isFinal: false)
        await until { flow.activity == .listening("brain dump, order tips and call the vendor") }
        await settle()
        await clock.fire(.thinking)
        await until { listener.isFinishing }
        await hear("and call the vendor")
        #expect(saved.jots.isEmpty)
        await hear("yes")
        #expect(saved.jots == ["order tips and call the vendor"])
    }

    /// What was waited before the name must not shorten the dump.
    @Test func theLimitStartsOverAtTheName() async {
        await startWaiting()
        // The clock starts in a task of its own, a moment after the microphone opens.
        await until { clock.count(.longest) == 1 }
        listener.hear("hey erlen brain dump, order tips", isFinal: false)
        await until { clock.count(.longest) == 2 }
        await clock.fireFirst(.longest)
        await settle()
        #expect(!listener.isFinishing && listener.isOpen)
    }

    @Test func aQuestionCalledByNameWaitsForAYes() async {
        await startWaiting()
        await hear("Hey Erlen, ask my PI about the gel")
        #expect(saved.jots.isEmpty)
        await hear("no")
        #expect(saved.jots.isEmpty)
        await hear("Hey Erlen, ask my PI about the gel")
        await hear("yes")
        #expect(saved.jots == ["about the gel"])
    }

    @Test func aDoubtfulQuestionWaitsForAYes() throws {
        var conversation = Conversation(parser: IntentParser(lexicon: try LabLexicon.bundled()))
        _ = conversation.hear("ask my PI about the gel")
        conversation.doubt()
        #expect(conversation.phase == .suggested(.init(intent: .jot(.question, "about the gel"), issues: [])))
    }

    @Test func aLongDumpIsReadBackShort() {
        let words = (1...40).map { "word\($0)" }.joined(separator: " ")
        let line = IntentText().understood(.jot(.dump, words))
        #expect(line.contains("40 words") && line.contains("word8") && !line.contains("word9"))
    }

    // MARK: "No, fifteen"

    private func conversation(after phrase: String) throws -> Conversation {
        var conversation = Conversation(parser: IntentParser(lexicon: try LabLexicon.bundled()))
        _ = conversation.hear(phrase)
        guard case .ready(let intent) = conversation.phase else { return conversation }
        conversation.finish(.init("Done."))
        conversation.remember(intent, canReplace: true)
        return conversation
    }

    @Test(arguments: [
        ("start a 60 minute timer", 15.0, TimeSpan.Unit.minutes), ("start a 120 minute timer", 15, .minutes),
        ("start a two hour timer", 15, .hours), ("start a 90 second timer", 15, .seconds), ("start a 10 minute timer", 15, .minutes),
    ])
    func aBareNumberTakesTheUnitThatWasSaid(phrase: String, number: Double, unit: TimeSpan.Unit) throws {
        var conversation = try conversation(after: phrase)
        _ = conversation.hear("no, fifteen")
        guard case .suggested(let suggestion) = conversation.phase else { return #expect(Bool(false), "not read back") }
        #expect(suggestion.intent == .startNamedTimer(name: nil, duration: TimeSpan(number, unit)))
    }

    @Test func anythingDoneSinceEndsTheCorrection() throws {
        let start = try conversation(after: "start a 10 minute timer")
        var bottle = start
        let request = ThingRequest(action: .find, kind: .stock, name: "kan")
        bottle.phase = .thing(.act(request))
        bottle.finishThing(.init("In the fridge."))
        var question = start
        question.remember(.timeLeft(name: nil), canReplace: true)
        for var conversation in [bottle, question] {
            _ = conversation.hear("no, three")
            #expect(conversation.phase == .notice(.nothingToCorrect))
        }
    }
}
