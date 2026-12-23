import Foundation
import Lexicon
import Testing

@testable import Benchside

@MainActor struct KitTests {
    private let store = FakeItemStore<ReagentKit>()
    private let lab: LabThings
    private let shelf = ItemKeeper(store: FakeItemStore<Stock>())
    private let handler: LabHandler
    private let parser: IntentParser
    private let day: CalendarDay

    init() throws {
        let today = try #require(CalendarDay(year: 2026, month: 12, day: 23))
        day = today
        lab = LabThings(kits: store)
        let lexicon = try LabLexicon.bundled()
        handler = LabHandler(lab: lab, shelf: shelf, lexicon: lexicon, today: { today })
        parser = IntentParser(lexicon: lexicon, today: { today }, firstWeekday: 1)
    }

    private func request(_ said: String) -> ThingRequest? {
        if case .thing(let request) = parser.parse(said).intent { request } else { nil }
    }

    private func readBack(_ request: ThingRequest) -> (words: String, needsYes: Bool)? {
        if case .ready(let words, _, let needsYes)? = handler.plan(request) { (words, needsYes) } else { nil }
    }

    @Test(arguments: [
        ("I added ethanol to the miniprep kit", ThingRequest.Action.change, "miniprep", "ethanol"),
        ("I added RNase A to buffer P1 to the miniprep kit", .change, "miniprep", "RNase A to buffer P1"),
        ("ethanol added to the miniprep kit", .change, "miniprep", "ethanol"),
        ("The ethanol was added to the miniprep kit.", .change, "miniprep", "ethanol"),
        ("RNase A has been added to the miniprep kit", .change, "miniprep", "RNase A"),
        ("I just opened the miniprep kit", .change, "miniprep", "opened"),
        ("when did I open the miniprep kit?", .find, "miniprep", "opened"),
        ("when was the miniprep kit opened", .find, "miniprep", "opened"),
        ("when did I add ethanol to the miniprep kit", .find, "miniprep", "ethanol"),
        ("when was ethanol added to the miniprep kit", .find, "miniprep", "ethanol"),
        ("add a kit called gel extraction", .make, "gel extraction", nil),
        ("add a miniprep kit", .make, "miniprep", nil),
        ("what did I add to the miniprep kit", .find, "miniprep", nil),
        ("did I add ethanol to the miniprep kit", .find, "miniprep", nil),
        ("is the miniprep kit set up", .find, "miniprep", nil),
        ("delete the miniprep kit", .remove, "miniprep", nil),
    ] as [(String, ThingRequest.Action, String, String?)])
    func hearsKits(said: String, action: ThingRequest.Action, name: String, text: String?) {
        let heard = request(said)
        #expect(heard?.kind == .kit && heard?.action == action && heard?.name == name, "\(said): \(String(describing: heard))")
        #expect(heard?.details[.text] == text.map { .words($0) })
    }

    /// Plans, conditions, questions and half sentences write nothing.
    @Test(arguments: [
        "ethanol should be added to the miniprep kit", "ethanol needs to be added to the miniprep kit",
        "once ethanol is added to the miniprep kit", "was ethanol added to the miniprep kit",
        "how much ethanol was added to the miniprep kit", "ethanol was not added to the miniprep kit",
        "no ethanol added to the miniprep kit", "I haven't opened the miniprep kit", "should I open the miniprep kit",
        "remind me to open the miniprep kit tomorrow at 9 am", "note ethanol added to the miniprep kit",
        "ethanol added to the lysis buffer", "added to the miniprep kit", "open the miniprep kit", "when did I open the window",
    ])
    func otherSentencesWriteNothing(said: String) {
        guard let heard = request(said) else { return }
        #expect(heard.kind != .kit || heard.action == .find || heard.action == .open, "\(said): \(heard)")
    }

    @Test func theOpeningDayIsKeptAndAnswered() throws {
        lab.kits.put(ReagentKit(name: "Miniprep").adding("Ethanol added", on: day.adding(-3)))
        let ask = try #require(request("when did I open the miniprep kit"))
        let unknown = try #require(readBack(ask))
        #expect(!unknown.needsYes && unknown.words.hasPrefix(Copy.text("kit.noDay")), "The ethanol says nothing about that.")
        let said = try #require(request("I opened the miniprep kit yesterday"))
        let words = try #require(readBack(said))
        #expect(words.needsYes && words.words.contains("Opened") && words.words.contains("22"))
        #expect(lab.kits.items[0].setup.count == 1)
        _ = try handler.carryOut(said)
        #expect(lab.kits.items[0].setup.map(\.text) == ["Ethanol added", "Opened"])
        let answer = try #require(readBack(ask)).words
        #expect(answer.contains("Opened") && answer.contains("22") && !answer.contains("Ethanol"))
        let asked = try #require(request("when was ethanol added to the miniprep kit"))
        let ethanol = try #require(readBack(asked)).words
        #expect(ethanol.contains("20") && !ethanol.contains("Opened"))
    }

    @Test func theDayCanBeCorrectedBeforeTheYes() throws {
        let said = try #require(request("ethanol added to the miniprep kit"))
        #expect(parser.things.correct(said, with: "no, yesterday")?.details[.madeOn] == .day(day.adding(-1)))
    }

    @Test func aNoteIsReadBackSavedAndTakenBack() throws {
        lab.kits.put(ReagentKit(name: "Miniprep kit"))
        let said = try #require(request("I added ethanol to the miniprep kit yesterday"))
        let words = try #require(readBack(said))
        #expect(words.needsYes && words.words.contains("Ethanol added") && words.words.contains("22"))
        #expect(lab.kits.items[0].setup.isEmpty, "Planning changes nothing.")
        let outcome = try handler.carryOut(said)
        #expect(lab.kits.items.count == 1)
        #expect(lab.kits.items[0].setup.map(\.day) == [day.adding(-1)])
        #expect(store.saved == lab.kits.items)
        outcome.undo?()
        #expect(lab.kits.items[0].setup.isEmpty)
    }

    @Test func aKitThatIsNotSavedIsMadeAfterTheYes() throws {
        let said = try #require(request("I added ethanol to the miniprep kit"))
        #expect(readBack(said)?.words.contains("Miniprep") == true)
        #expect(lab.kits.items.isEmpty)
        _ = try handler.carryOut(said)
        #expect(lab.kits.items.map(\.name) == ["Miniprep"] && lab.kits.items[0].setup.count == 1)
    }

    @Test func twoKitsWithOneNameAreAskedAbout() throws {
        for _ in 0..<2 { lab.kits.put(ReagentKit(name: "Miniprep")) }
        guard case .which(.name, let choices)? = handler.plan(try #require(request("delete the miniprep kit"))) else {
            Issue.record("It has to ask."); return
        }
        #expect(choices.count == 2)
    }

    @Test func theAnswerIsWhatWasWritten() throws {
        lab.kits.put(ReagentKit(name: "Miniprep").adding("Ethanol added", on: day))
        let asked = try #require(request("did I add ethanol to the miniprep kit"))
        let answer = try #require(readBack(asked))
        #expect(!answer.needsYes && answer.words.contains("Ethanol added"))
        #expect(handler.plan(ThingRequest(action: .find, kind: .kit, name: "gel")) == .refused(Copy.text("kit.unknown", "gel")))
    }

    @Test func theFormKeepsALineThatWasNotAddedYet() throws {
        var draft = KitDraft(ReagentKit(name: "Miniprep").adding("RNase added", on: day))
        draft.line = "Ethanol added"
        draft.day = day.adding(-2)
        let kit = try draft.kit()
        #expect(kit.setup.map(\.text) == ["Ethanol added", "RNase added"])
        #expect(kit.id == draft.id)
        draft.name = " "
        #expect(throws: KitDraft.Problem.noName) { try draft.kit() }
    }

    @Test func aSavedKitOpensAgain() throws {
        let kit = ReagentKit(name: "Miniprep").adding("Ethanol added", on: day)
        #expect(try JSONDecoder().decode(ReagentKit.self, from: JSONEncoder().encode(kit)) == kit)
    }
}

/// "I thawed the kan", from the words to the bottle.
@MainActor struct SpokenThawTests {
    @Test func aThawIsCountedAfterTheYes() throws {
        let today = try #require(CalendarDay(year: 2026, month: 12, day: 23))
        let shelf = ItemKeeper(store: FakeItemStore<Stock>())
        let book = LocationBook(keeper: ItemKeeper(store: FakeItemStore<Location>()), holders: [shelf])
        let lexicon = try LabLexicon.bundled()
        let defaults = try #require(UserDefaults(suiteName: "thaw.\(UUID())"))
        let handler = ShelfHandler(
            shelf: shelf, book: book, profile: ProfileKeeper(defaults: defaults), lexicon: lexicon, today: { today })
        var kan = Stock(name: "Kan", concentration: try LabelConcentration(50, .milligramsPerMilliliter))
        kan.thawLimit = 2
        shelf.put(kan.thawed(on: today.adding(-9)))
        let parser = IntentParser(lexicon: lexicon, today: { today }, firstWeekday: 1)
        guard case .thing(let said) = parser.parse("I thawed the kan yesterday").intent else { Issue.record("Not heard."); return }
        guard case .ready(let words, _, true)? = handler.plan(said) else { Issue.record("No read-back."); return }
        #expect(words.contains("Kan") && words.contains("22"))
        #expect(shelf.items[0].thawCount == 1)
        let outcome = try handler.carryOut(said)
        #expect(shelf.items[0].thaws == [today.adding(-9), today.adding(-1)])
        #expect(outcome.message.contains("2"), "The person's own limit is stated once it is reached.")
        outcome.undo?()
        #expect(shelf.items[0].thawCount == 1 && shelf.items[0].thawLimit == 2)
    }
}
