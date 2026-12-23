import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Spots by voice, from the words to the box.
@MainActor struct ShelfSpotTests {
    private let shelf = ItemKeeper(store: FakeItemStore<Stock>())
    private let book: LocationBook
    private let handler: ShelfHandler
    private let parser: IntentParser
    private let box = Location(name: "Box A", kind: .box, grid: GridShape(rows: 9, columns: 9))
    private let shelfBoard = Location(name: "Top shelf")
    private let kan: Stock
    private let amp: Stock

    init() throws {
        let lexicon = try LabLexicon.bundled()
        parser = IntentParser(lexicon: lexicon)
        book = LocationBook(keeper: ItemKeeper(store: FakeItemStore<Location>()), holders: [shelf])
        let profile = ProfileKeeper(defaults: try #require(UserDefaults(suiteName: "spots.\(UUID())")))
        handler = ShelfHandler(shelf: shelf, book: book, profile: profile, lexicon: lexicon)
        for place in [box, shelfBoard] { book.put(place) }
        kan = Stock(name: "Kan", concentration: try LabelConcentration(50, .milligramsPerMilliliter))
        var there = Stock(name: "Amp", concentration: try LabelConcentration(100, .milligramsPerMilliliter))
        there.place = Place(box.id, Self.well("A1"))
        amp = there
        shelf.put(kan)
        shelf.put(amp)
    }

    private static func well(_ name: String) -> Well? {
        if case .well(let well)? = SpotWords(name)?.spot { well } else { nil }
    }

    private func hear(_ said: String) throws -> ThingRequest {
        guard case .thing(let request) = parser.parse(said).intent else { throw NotAThing(said: said) }
        return request
    }

    private struct NotAThing: Error { let said: String }

    private func words(_ request: ThingRequest) -> String? {
        if case .ready(let words, _, _)? = handler.plan(request) { words } else { nil }
    }

    private func question(_ request: ThingRequest) -> String? {
        if case .missing(.location, let question)? = handler.plan(request) { question } else { nil }
    }

    @Test(arguments: [
        ("put the kan in Box A, C4", "C4"), ("put the kan in C4 of box A", "C4"), ("move the kan to spot C4 in box A", "C4"),
        ("put the kan in the next free spot in box A", "A2"), ("move the kan to box a c four", "C4"),
    ])
    func aBottleGoesIntoASpotAfterAYes(said: String, spot: String) throws {
        let request = try hear(said)
        let words = try #require(words(request))
        #expect(words.contains("\(spot), Box A"))
        #expect(shelf[kan.id] == kan, "Planning changes nothing.")
        let outcome = try handler.carryOut(request)
        #expect(shelf[kan.id]?.place == Place(box.id, Self.well(spot)))
        outcome.undo?()
        #expect(shelf[kan.id] == kan && shelf[amp.id] == amp)
    }

    @Test func aNewBottleCanHaveASpot() throws {
        let request = try hear("add a bottle of 25 mg/mL tet in box A, B2")
        #expect(words(request)?.contains("B2, Box A") == true)
        let outcome = try handler.carryOut(request)
        #expect(shelf.items.last?.place == Place(box.id, Self.well("B2")))
        outcome.undo?()
        #expect(shelf.items == [kan, amp])
    }

    @Test func aTakenSpotIsAskedAboutAndNothingIsPushedOut() throws {
        var request = try hear("put the kan in box A, A1")
        let asked = try #require(question(request))
        #expect(asked.contains("Amp") && asked.contains("A2"))
        #expect(throws: ShelfHandler.Changed.self) { try handler.carryOut(request) }
        request = try #require(parser.things.answer("A2", to: .location, choices: [], in: request))
        #expect(words(request)?.contains("A2, Box A") == true)
        _ = try handler.carryOut(request)
        #expect(shelf[amp.id] == amp && shelf[kan.id]?.place == Place(box.id, Self.well("A2")))
    }

    @Test func aSpotTakenBeforeTheYesStopsIt() throws {
        let request = try hear("put the kan in box A, C4")
        _ = try #require(words(request))
        try book.move(amp.id, to: Place(box.id, Self.well("C4")))
        #expect(throws: ShelfHandler.Changed.self) { try handler.carryOut(request) }
        #expect(shelf[kan.id] == kan)
    }

    @Test func aSpotWithoutABoxMeansTheSameBox() throws {
        #expect(words(try hear("move the amp to C5"))?.contains("C5, Box A") == true)
        var request = try hear("move the kan to C5")
        #expect(question(request) == Copy.text("kept.ask.box"))
        request = try #require(parser.things.answer("box A", to: .location, choices: [], in: request))
        #expect(words(request)?.contains("C5, Box A") == true)
    }

    @Test func aSpotThatIsNotThereIsAskedAboutAgain() throws {
        #expect(question(try hear("put the kan in box A, C12"))?.contains("I9") == true)
        #expect(question(try hear("put the kan in top shelf C4")) == Copy.text("kept.noSpots", "Top shelf"))
    }

    @Test func aNoChangesOnlyTheSpot() throws {
        let request = try hear("put the kan in box A, C4")
        let changed = try #require(parser.things.correct(request, with: "no, D2"))
        #expect(words(changed)?.contains("D2, Box A") == true)
    }

    @Test func aBoxCalledLikeASpotIsStillABox() throws {
        let odd = Location(name: "Box C4")
        book.put(odd)
        let request = try hear("put the kan in box C4")
        _ = try #require(words(request))
        _ = try handler.carryOut(request)
        #expect(shelf[kan.id]?.place == Place(odd.id))
    }

    @Test func twoBoxesWithOneNameAreAQuestionAndTheSpotIsKept() throws {
        let twin = Location(name: "Box A", inside: shelfBoard.id, kind: .box, grid: GridShape(rows: 9, columns: 9))
        book.put(twin)
        var request = try hear("put the kan in box A, C4")
        guard case .which(.location, let choices)? = handler.plan(request) else {
            Issue.record("It has to ask which.")
            return
        }
        #expect(Set(choices.map(\.id)) == [box.id, twin.id])
        request.picked[.location] = twin.id
        #expect(words(request)?.contains("C4, Box A, Top shelf") == true)
    }

    @Test(arguments: [
        ("what's in A1 of box A?", "A1 in Box A: Amp, 100\u{a0}mg/mL."), ("what's in box A, C4", "C4 in Box A is empty."),
        ("next free spot in box A", "A2 is the next free spot in Box A."),
        ("what's the next free spot in box A?", "A2 is the next free spot in Box A."),
        ("where's the next free spot in box A", "A2 is the next free spot in Box A."),
    ])
    func looksWithoutAYes(said: String, answer: String) throws {
        let request = try hear(said)
        #expect(handler.plan(request).map { if case .ready(answer, _, false) = $0 { true } else { false } } == true, "\(String(describing: handler.plan(request)))")
        _ = try handler.carryOut(request)
        #expect(shelf.items == [kan, amp])
    }

    @Test func lookingAsksWhichBoxAndSaysWhenThereAreNoSpots() throws {
        var request = try hear("what's in A1?")
        #expect(question(request) == Copy.text("kept.ask.box"))
        request = try #require(parser.things.answer("box A", to: .location, choices: [], in: request))
        #expect(words(request)?.contains("Amp") == true)
        #expect(handler.plan(try hear("next free spot in top shelf")) == .refused(Copy.text("kept.noSpots.look", "Top shelf")))
    }

    @Test func aFullBoxSaysSo() throws {
        let tiny = Location(name: "Rack 1", kind: .rack, grid: GridShape(rows: 1, columns: 1))
        book.put(tiny)
        try book.move(amp.id, to: Place(tiny.id, Self.well("A1")))
        #expect(words(try hear("next free spot in rack 1")) == Copy.text("kept.full.look", "Rack 1"))
        #expect(question(try hear("put the kan in the next free spot in rack 1")) == Copy.text("kept.full", "Rack 1"))
    }
}
