import Foundation
import Lexicon
import Testing

@testable import Benchside

@MainActor struct LowListTests {
    private let store = FakeItemStore<LowItem>()
    private let lab: LabThings
    private let shelf = ItemKeeper(store: FakeItemStore<Stock>())
    private let handler: LabHandler
    private let parser: IntentParser
    private let day: CalendarDay

    init() throws {
        let today = try #require(CalendarDay(year: 2026, month: 12, day: 23))
        day = today
        lab = LabThings(low: store)
        let lexicon = try LabLexicon.bundled()
        handler = LabHandler(lab: lab, shelf: shelf, lexicon: lexicon, today: { today })
        parser = IntentParser(lexicon: lexicon, today: { today }, firstWeekday: 1)
    }

    private func request(_ said: String) -> ThingRequest? {
        if case .thing(let request) = parser.parse(said).intent { request } else { nil }
    }

    @Test(arguments: [
        ("that's the last of the kan", ThingRequest.Action.make, "kan"), ("we're low on filter tips", .make, "filter tips"),
        ("I'm out of agarose", .make, "agarose"), ("we are running low on gloves", .make, "gloves"),
        ("add filter tips to the running low list", .make, "filter tips"),
        ("take the kan off the low list", .remove, "kan"), ("we got more filter tips", .remove, "filter tips"),
        ("what are we low on?", .find, nil), ("what's running low", .find, nil),
    ] as [(String, ThingRequest.Action, String?)])
    func hearsTheList(said: String, action: ThingRequest.Action, name: String?) {
        #expect(request(said) == ThingRequest(action: action, kind: .lowItem, name: name), "\(said)")
    }

    @Test(arguments: ["put the kan in box A", "add a bottle of kan", "remove the kan from box A"])
    func otherRequestsStayWhatTheyWere(said: String) { #expect(request(said)?.kind != .lowItem) }

    @Test func aBottleGoesOnTheListAsItsLabelSaysIt() throws {
        shelf.put(Stock(name: "Kanamycin", concentration: try LabelConcentration(50, .milligramsPerMilliliter)))
        let said = try #require(request("that's the last of the kan"))
        guard case .ready(let words, _, true)? = handler.plan(said) else { Issue.record("No read-back."); return }
        #expect(words.contains("Kanamycin") && lab.low.items.isEmpty)
        let outcome = try handler.carryOut(said)
        #expect(lab.low.items.map(\.name) == ["Kanamycin"] && store.saved == lab.low.items)
        #expect(shelf.items.count == 1, "The bottle stays.")
        #expect(handler.plan(said) == .refused(Copy.text("low.already", "Kanamycin")))
        outcome.undo?()
        #expect(lab.low.items.isEmpty)
    }

    @Test func theAnswerReadsTheList() throws {
        let ask = try #require(request("what are we low on"))
        #expect(handler.plan(ask) == .ready(readBack: Copy.text("low.empty"), spoken: Copy.text("low.empty"), needsYes: false))
        lab.runningLow("Filter tips", on: day)
        #expect(lab.runningLow("filter tips ", on: day) == nil, "Nothing is on it twice.")
        #expect(lab.runningLow("  ") == nil)
        lab.runningLow("Agarose", on: day)
        // The list has changed since, so the old answer no longer counts.
        #expect(throws: (any Error).self) { try handler.carryOut(ask) }
        _ = handler.plan(ask)
        #expect(try handler.carryOut(ask).message == Copy.text("low.answer", "Filter tips, Agarose"))
        #expect(lab.lowList.note.hasSuffix("- Filter tips\n- Agarose"))
    }

    @Test func takingOffNeedsAYesAndCanBeTakenBack() throws {
        let item = try #require(lab.runningLow("Agarose", on: day))
        let said = try #require(request("we got more agarose"))
        guard case .ready(_, _, true)? = handler.plan(said) else { Issue.record("No read-back."); return }
        let outcome = try handler.carryOut(said)
        #expect(lab.low.items.isEmpty)
        outcome.undo?()
        #expect(lab.low.items == [item])
    }
}
