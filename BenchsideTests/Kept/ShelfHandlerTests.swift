import Foundation
import Lexicon
import Testing

@testable import Benchside

@MainActor struct ShelfHandlerTests {
    private let shelf = ItemKeeper(store: FakeItemStore<Stock>())
    private let book: LocationBook
    private let handler: ShelfHandler
    private let freezer = Location(name: "Freezer 2")
    private let box: Location
    private let kan: Stock
    private let today: CalendarDay

    init() throws {
        let day = try #require(CalendarDay(year: 2026, month: 12, day: 23))
        today = day
        box = Location(name: "Box A", inside: freezer.id)
        book = LocationBook(keeper: ItemKeeper(store: FakeItemStore<Location>()), holders: [shelf])
        let defaults = try #require(UserDefaults(suiteName: "shelf.\(UUID())"))
        let profile = ProfileKeeper(defaults: defaults)
        profile.profile.typedInitials = "AT"
        handler = ShelfHandler(shelf: shelf, book: book, profile: profile, lexicon: try .bundled(), today: { day })
        kan = Stock(name: "Kan", concentration: try LabelConcentration(50, .milligramsPerMilliliter), location: box.id)
        for place in [freezer, box] { book.put(place) }
        shelf.put(kan)
    }

    private func ask(
        _ action: ThingRequest.Action, _ kind: ThingRequest.Kind?, _ name: String?,
        _ details: [ThingRequest.Field: ThingRequest.Detail] = [:]
    ) -> ThingRequest {
        ThingRequest(action: action, kind: kind, name: name, details: details)
    }

    private func readBack(_ request: ThingRequest) throws -> String {
        guard case .ready(let words, _, _)? = handler.plan(request) else {
            throw Unexpected(plan: String(describing: handler.plan(request)))
        }
        return words
    }

    private struct Unexpected: Error { let plan: String }

    // MARK: Add

    @Test func aBottleIsAddedWithTheUnitThatWasSaid() throws {
        let request = ask(.make, .stock, "amp", [
            .concentration: .concentration(try LabelConcentration(5000, .microgramsPerMilliliter)),
            .location: .words("box A in freezer two"),
        ])
        let words = try readBack(request)
        #expect(words.contains("µg/mL") && words.contains("Box A, Freezer 2") && words.contains("AT"))
        #expect(shelf.items == [kan], "Planning changes nothing.")
        let outcome = try handler.carryOut(request)
        let amp = try #require(shelf.items.last)
        #expect(amp.concentration == (try LabelConcentration(5000, .microgramsPerMilliliter)))
        #expect(amp.location == box.id && amp.made == today && amp.initials == "AT")
        outcome.undo?()
        #expect(shelf.items == [kan])
    }

    @Test func aMissingConcentrationIsAskedForAndNeverFilledIn() {
        guard case .missing(.concentration, _)? = handler.plan(ask(.make, .stock, "kan")) else {
            Issue.record("It has to ask.")
            return
        }
    }

    @Test func optionalThingsAreNotAskedFor() throws {
        let request = ask(.make, .stock, "amp", [.concentration: .concentration(try LabelConcentration(1, .molar))])
        #expect(handler.plan(request).map { if case .ready(_, _, let needsYes) = $0 { needsYes } else { false } } == true)
    }

    @Test func aLocationThatIsNotSavedIsAskedAboutAgain() throws {
        var request = ask(.make, .stock, "amp", [
            .concentration: .concentration(try LabelConcentration(1, .molar)), .location: .words("shelf nine"),
        ])
        guard case .missing(.location, let question)? = handler.plan(request) else {
            Issue.record("It has to ask.")
            return
        }
        #expect(question.contains("shelf nine"))
        request.details[.location] = .words("no location")
        _ = try readBack(request)
    }

    @Test func aDayInTheFutureIsAskedAboutAgain() throws {
        let request = ask(.make, .stock, "amp", [
            .concentration: .concentration(try LabelConcentration(1, .molar)),
            .madeOn: .day(today.adding(1)),
        ])
        guard case .missing(.madeOn, _)? = handler.plan(request) else {
            Issue.record("It has to ask.")
            return
        }
    }

    @Test(arguments: [("a t", "AT"), ("A.T.", "AT"), ("at", "AT"), ("Ada Test", "AT")])
    func initialsAreHeardInSeveralWays(said: String, initials: String) {
        #expect(ShelfHandler.initials(said) == initials)
    }

    // MARK: Two that match

    @Test func twoBottlesAreAlwaysAQuestion() throws {
        let weak = Stock(name: "kanamycin", concentration: try LabelConcentration(10, .milligramsPerMilliliter))
        shelf.put(weak)
        var request = ask(.remove, .stock, "kan")
        guard case .which(.name, let choices)? = handler.plan(request) else {
            Issue.record("It has to ask which.")
            return
        }
        #expect(Set(choices.map(\.id)) == [kan.id, weak.id])
        #expect(Set(choices.map(\.label)).count == 2)
        #expect(throws: ShelfHandler.Changed.self) { try handler.carryOut(request) }
        request.picked[.name] = weak.id
        _ = try readBack(request)
        try handler.carryOut(request).undo?()
        #expect(Set(shelf.items) == [kan, weak])
    }

    @Test func aNameThatIsABottleAndALocationIsAQuestion() {
        book.put(Location(name: "kan"))
        guard case .which(.name, let choices)? = handler.plan(ask(.remove, nil, "kan")) else {
            Issue.record("It has to ask which.")
            return
        }
        #expect(choices.count == 2)
        #expect(handler.plan(ask(.remove, nil, "miniprep")) == nil, "Another feature may know it.")
    }

    // MARK: Change and delete

    @Test func aBottleMovesAndEverythingElseStays() throws {
        let request = ask(.change, .stock, "kan", [.location: .words("freezer 2")])
        _ = try readBack(request)
        let outcome = try handler.carryOut(request)
        var moved = kan
        moved.location = freezer.id
        #expect(shelf.items == [moved])
        outcome.undo?()
        #expect(shelf.items == [kan])
        #expect(handler.plan(ask(.change, .stock, "kan", [.location: .words("box a")])) == .refused(Copy.text("kept.same")))
    }

    @Test func aYesCountsOnlyForWhatWasReadBack() throws {
        let request = ask(.remove, .stock, "kan")
        _ = try readBack(request)
        var edited = kan
        edited.note = "second prep"
        shelf.put(edited)
        #expect(throws: ShelfHandler.Changed.self) { try handler.carryOut(request) }
        #expect(shelf.items == [edited])
    }

    @Test func deletingALocationSaysWhatStays() throws {
        let request = ask(.remove, .location, "box A", [.location: .words("freezer 2")])
        let words = try readBack(request)
        #expect(words.contains(Copy.text("place.delete.things.one")))
        let outcome = try handler.carryOut(request)
        #expect(shelf[kan.id]?.location == freezer.id)
        outcome.undo?()
        #expect(shelf[kan.id] == kan && book.list[box.id] != nil)
    }

    @Test func aLocationIsMadeInsideAnother() throws {
        let request = ask(.make, .location, "Box B", [.location: .words("freezer two")])
        #expect(try readBack(request).contains("Box B, Freezer 2"))
        _ = try handler.carryOut(request)
        #expect(book.list.named("Box B").first?.inside == freezer.id)
        let twin = ask(.make, .location, "box b", [.location: .words("freezer two")])
        #expect(handler.plan(twin) == .refused(Copy.text("place.problem.twin")))
    }

    // MARK: Find

    @Test func findingLooksAndNeedsNoYes() throws {
        for request in [ask(.find, nil, "kan"), ask(.find, .location, "box A"), ask(.find, .stock, nil, [.location: .words("freezer 2")])] {
            guard case .ready(let words, _, false)? = handler.plan(request) else {
                Issue.record("\(request)")
                continue
            }
            #expect(words.contains("50"), "The number comes from the saved bottle.")
        }
        #expect(handler.plan(ask(.find, .stock, "tet")) == .refused(Copy.text("kept.noBottle", "tet")))
    }

    @Test func unitsAreShownShortAndSaidInFull() {
        guard case .ready(let shown, let said?, _)? = handler.plan(ask(.find, .stock, "kan")) else {
            Issue.record("There is one kan.")
            return
        }
        #expect(shown.contains("mg/mL") && said.contains("milligrams per milliliter"))
    }

    @Test func savedIsNotTheWholeStoryWhenTheFileFails() throws {
        let store = FakeItemStore<Stock>()
        let shelf = ItemKeeper(store: store)
        shelf.put(kan)
        let defaults = try #require(UserDefaults(suiteName: "shelf.\(UUID())"))
        let handler = ShelfHandler(
            shelf: shelf, book: book, profile: ProfileKeeper(defaults: defaults), lexicon: handler.lexicon)
        store.isBroken = true
        let outcome = try handler.carryOut(ask(.change, .stock, "kan", [.text: .words("second prep")]))
        #expect(outcome.message.contains(Copy.text("stock.notice.notSaved")))
    }

    @Test func whatWasFoundCanBeOpened() throws {
        var shown: [KeptThing] = []
        handler.show = { shown = $0 }
        try handler.carryOut(ask(.find, .stock, "kan")).open?()
        #expect(shown == [.stock(kan)])
    }

    @Test func aRangeOfDaysIsNamedAndUndatedBottlesAreCounted() throws {
        var amp = Stock(name: "Amp", concentration: try LabelConcentration(100, .milligramsPerMilliliter))
        amp.made = today.adding(-3)
        shelf.put(amp)
        let days = today.adding(-7)...today
        let words = try readBack(ask(.find, .stock, nil, [.madeOn: .days(days)]))
        #expect(words.contains("Dec 16, 2026") && words.contains("Dec 23, 2026"))
        #expect(words.contains("Amp") && !words.contains("Kan") && words.contains(Copy.text("kept.undated.one")))
        let none = try readBack(ask(.find, .stock, nil, [.madeOn: .day(today)]))
        #expect(!none.contains("Amp") && none.contains(Copy.text("kept.undated.one")))
    }

    @Test func aNameThatIsAlmostRightIsOfferedAndNeverUsed() throws {
        let request = ask(.change, .stock, "kan", [.location: .words("bogs a")])
        guard case .missing(.location, let question)? = handler.plan(request) else {
            Issue.record("It has to ask.")
            return
        }
        #expect(!question.contains("Freezer 2"))
        guard case .missing(.location, let close)? = handler.plan(ask(.change, .stock, "kan", [.location: .words("box B")])) else {
            Issue.record("It has to ask.")
            return
        }
        #expect(close.contains("Box A"))
        #expect(shelf.items == [kan])
        #expect(LocationList([box]).close(to: "a").isEmpty && LocationList([box]).close(to: "centrifuge").isEmpty)
    }
}
