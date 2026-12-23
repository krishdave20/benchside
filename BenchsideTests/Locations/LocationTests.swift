import Foundation
import Testing

@testable import Benchside

struct LocationListTests {
    private let freezer = Location(name: "Freezer 2")
    private let door = Location(name: "Door")
    private let box: Location
    private let list: LocationList

    init() {
        box = Location(name: "Box A", inside: freezer.id)
        list = LocationList([door, box, freezer])
    }

    @Test func aLocationIsNamedWithWhatItIsIn() {
        #expect(list.label(box.id) == "Box A, Freezer 2")
        #expect(list.label(freezer.id) == "Freezer 2")
        #expect(list.label(nil) == nil)
        #expect(list.label(UUID()) == nil)
    }

    @Test func theOutlinePutsInnerOnesUnderTheirOwn() {
        #expect(list.outline.map(\.location) == [door, freezer, box])
        #expect(list.outline.map(\.depth) == [0, 0, 1])
        // Its freezer is gone, so it stands alone.
        #expect(LocationList([box]).outline.map(\.depth) == [0])
    }

    @Test func nothingGoesInsideItself() {
        #expect(!list.canPut(freezer.id, inside: freezer.id))
        #expect(!list.canPut(freezer.id, inside: box.id))
        #expect(list.canPut(box.id, inside: door.id))
        #expect(list.canPut(freezer.id, inside: nil))
        var draft = LocationDraft(freezer)
        draft.inside = box.id
        #expect(throws: LocationDraft.Problem.loop) { try draft.location(in: list) }
    }

    @Test func aLoopInTheFileStillShowsEveryLocationOnce() {
        let (a, b) = (UUID(), UUID())
        let loop = LocationList([Location(id: a, name: "a", inside: b), Location(id: b, name: "b", inside: a)])
        #expect(loop.outline.count == 2)
        #expect(loop.label(a) == "a, b")
    }

    @Test func recentOnesComeNewestFirst() {
        var (old, new) = (door, freezer)
        old.used = Date(timeIntervalSince1970: 1)
        new.used = Date(timeIntervalSince1970: 2)
        #expect(LocationList([old, box, new]).recent(3) == [new, old])
        #expect(LocationList([old, box, new]).recent(1) == [new])
    }

    @Test(arguments: ["box a", "BoxA", " BOX  A "]) func nearlyTheSameNameIsFound(typed: String) {
        #expect(list.named(typed) == [box])
        #expect(throws: LocationDraft.Problem.twin) { try LocationDraft(name: typed, inside: freezer.id).location(in: list) }
    }

    @Test func twoFreezersCanEachHaveABoxA() throws {
        #expect(try LocationDraft(name: "Box A", inside: door.id).location(in: list).inside == door.id)
        #expect(throws: LocationDraft.Problem.noName) { try LocationDraft(name: "  ").location(in: list) }
    }

    @Test func aRenameKeepsEverythingElse() throws {
        var used = box
        used.used = .now
        var draft = LocationDraft(used)
        draft.name = "Primers"
        let renamed = try draft.location(in: LocationList([freezer, used]))
        #expect(renamed == Location(id: box.id, name: "Primers", inside: freezer.id, used: used.used))
    }
}

@MainActor struct LocationBookTests {
    private let shelf = ItemKeeper(store: FakeItemStore<Stock>())
    private let places = ItemKeeper(store: FakeItemStore<Location>())
    private let book: LocationBook
    private let freezer = Location(name: "Freezer 2")
    private let box: Location
    private let kan: Stock

    init() throws {
        box = Location(name: "Box A", inside: freezer.id)
        kan = Stock(name: "kan", concentration: try LabelConcentration(50, .milligramsPerMilliliter), location: box.id)
        book = LocationBook(keeper: places, holders: [shelf])
        for place in [freezer, box] { book.put(place) }
        shelf.put(kan)
    }

    @Test func aNewNameShowsOnWhatIsKeptThere() {
        var renamed = box
        renamed.name = "Primers"
        book.put(renamed)
        #expect(StockText(places: book.list).label(kan).contains("Primers, Freezer 2"))
        #expect(shelf[kan.id] == kan)
    }

    @Test func deletingALocationKeepsWhatWasInIt() {
        #expect(book.count(in: box.id) == 1)
        let undo = book.remove(box.id)
        #expect(book.list[box.id] == nil)
        #expect(shelf[kan.id]?.location == nil)
        undo()
        #expect(book.list.label(shelf[kan.id]?.location) == "Box A, Freezer 2")
    }

    @Test func thingsCanMoveSomewhereElse() {
        let undo = book.remove(box.id, movingThingsTo: freezer.id)
        #expect(shelf[kan.id]?.location == freezer.id)
        undo()
        #expect(shelf[kan.id] == kan)
    }

    @Test func innerLocationsMoveOutOneStep() {
        let undo = book.remove(freezer.id)
        #expect(book.list[box.id]?.inside == nil)
        #expect(shelf[kan.id] == kan)
        undo()
        #expect(book.list[box.id] == box)
    }

    @Test func undoLeavesAloneWhatWasMovedSince() {
        let undo = book.remove(box.id)
        shelf.move([kan.id], to: freezer.id)
        undo()
        #expect(shelf[kan.id]?.location == freezer.id)
    }

    @Test func puttingSomethingThereMakesItRecent() {
        book.use(box.id, at: Date(timeIntervalSince1970: 5))
        book.use(nil)
        #expect(book.list.recent(3).map(\.id) == [box.id])
    }
}
