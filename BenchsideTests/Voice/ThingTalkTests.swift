import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Whole exchanges about bottles, from the words to what ends up on the shelf.
@MainActor @Suite struct ThingTalkTests {
    private let shelf = ItemKeeper(store: FakeItemStore<Stock>())
    private let book: LocationBook
    private let flow: VoiceFlow
    private let speaker = FakeSpeaker()
    private let listener = FakeListener()
    private let box = Location(name: "Box A")
    private let kan: Stock

    init() throws {
        let lexicon = try LabLexicon.bundled()
        book = LocationBook(keeper: ItemKeeper(store: FakeItemStore<Location>()), holders: [shelf])
        kan = Stock(name: "Kan", concentration: try LabelConcentration(50, .milligramsPerMilliliter))
        book.put(box)
        shelf.put(kan)
        let waits = FakeClock()
        flow = VoiceFlow(
            parser: IntentParser(lexicon: lexicon), listener: listener, speaker: speaker, phrases: ["amp"],
            wait: { await waits.wait($0) })
        let profile = ProfileKeeper(defaults: try #require(UserDefaults(suiteName: "talk.\(UUID())")))
        flow.things = ThingDesk([ShelfHandler(shelf: shelf, book: book, profile: profile, lexicon: lexicon)])
    }

    private func type(_ text: String) async {
        flow.submit(typed: text)
        await settle()
    }

    private var readBack: String? {
        if case .thing(.confirm(let proposal)) = flow.conversation.phase { proposal.readBack } else { nil }
    }

    private var question: ThingStep.Question? {
        if case .thing(.ask(let question)) = flow.conversation.phase { question } else { nil }
    }

    private var isDone: Bool { if case .done = flow.conversation.phase { true } else { false } }

    @Test func addsABottleAndSaysWhatItSaved() async throws {
        await type("add a bottle of 100 mg/mL amp in box a")
        #expect(shelf.items.count == 2)
        guard case .done(let reply) = flow.conversation.phase else { Issue.record("not done"); return }
        #expect(reply.text.contains("100") && reply.text.contains("Box A"))
        #expect(shelf.items.last?.concentration == (try LabelConcentration(100, .milligramsPerMilliliter)))
        #expect(shelf.items.last?.location == box.id)
        await type("yes")
        #expect(shelf.items.count == 2)
    }

    @Test func asksForTheConcentrationAndNeverInventsOne() async throws {
        await type("add a bottle of amp")
        #expect(question?.field == .concentration)
        // A number without a unit is not an answer.
        await type("fifty")
        #expect(question?.wasUnclear == true)
        await type("fifty milligrams per mil")
        #expect(shelf.items.count == 2)
        await type("scratch that")
        #expect(shelf.items == [kan])
    }

    @Test func asksWhichKindOfPercent() async throws {
        await type("add a bottle of 10 percent SDS")
        #expect(question?.text == Copy.text("ask.percentType"))
        await type("weight per volume")
        await type("yes")
        #expect(shelf.items.last?.concentration == (try LabelConcentration(10, .percentWeightVolume)))
    }

    @Test func aCorrectionReplacesTheBottle() async throws {
        await type("add a bottle of 50 mg/mL amp")
        await type("no, make that 15 mg/mL")
        #expect(shelf.items.count == 2)
        #expect(shelf.items.last?.concentration == (try LabelConcentration(15, .milligramsPerMilliliter)))
    }

    /// Heard two ways, so what will be saved is read back first.
    @Test func aDoubtfulBottleWaitsForAYes() async throws {
        flow.tapTarget()
        await until { listener.isOpen }
        let said = "add a bottle of 100 mg/mL amp"
        listener.hear(said, isFinal: true, hearings: [[said], ["at a bottle of"]])
        await until { readBack != nil && listener.isOpen }
        #expect(shelf.items == [kan])
        listener.hear("yes", isFinal: true, hearings: [["yes"], ["yeah"]])
        await until { shelf.items.count == 2 }
    }

    @Test func twoBottlesAreAQuestion() async throws {
        let weak = Stock(name: "Kan", concentration: try LabelConcentration(10, .milligramsPerMilliliter))
        shelf.put(weak)
        await type("delete the kan bottle")
        #expect(question?.choices.count == 2)
        await type("the ten one")
        #expect(readBack?.contains("10") == true)
        await type("yes")
        #expect(shelf.items == [kan])
        await type("scratch that")
        #expect(Set(shelf.items) == [kan, weak])
    }

    @Test func aTapPicksOneToo() async throws {
        shelf.put(Stock(name: "Kan", concentration: try LabelConcentration(10, .milligramsPerMilliliter)))
        await type("move the kan to box A")
        let first = try #require(question?.choices.first)
        flow.pick(first)
        await settle()
        #expect(shelf[first.id]?.location == box.id)
    }

    @Test func findingAnswersAtOnce() async {
        await type("where's my kan")
        #expect(isDone)
        await type("where's my flux capacitor")
        #expect(flow.conversation.phase == .done(.init(Copy.text("kept.unknown", "flux capacitor"))))
    }

    /// "Scratch that" is about the last thing that happened, not the last bottle.
    @Test func undoIsGoneAfterSomethingElse() async {
        await type("delete the kan bottle")
        await type("yes")
        #expect(shelf.items.isEmpty)
        await type("how much 100x amp for 10 mL")
        await type("yes")
        await type("scratch that")
        #expect(shelf.items.isEmpty)
        #expect(flow.conversation.phase == .notAvailable(.command(.undo)))
    }

    @Test func aNewRequestReplacesTheQuestion() async {
        await type("add a bottle of amp")
        await type("how much 100x amp for 10 mL")
        if case .answered = flow.conversation.phase {} else { Issue.record("\(flow.conversation.phase)") }
        #expect(shelf.items == [kan])
    }

    @Test func worksByVoiceAndKnowsTheNames() async {
        flow.setHandsFree(true)
        await until { flow.activity == .waiting && listener.isOpen }
        #expect(listener.phrases.contains("Box A") && listener.phrases.contains("Kan"))
        listener.hear("Hey Erlen delete the kan bottle", isFinal: true)
        await until { readBack != nil && listener.isOpen && flow.activity != .waiting }
        #expect(speaker.said.last?.contains("milligrams per milliliter") == true)
        listener.hear("yes", isFinal: true)
        await until { shelf.items.isEmpty }
        flow.setHandsFree(false)
    }
}
