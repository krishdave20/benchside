import Foundation
import SwiftData
import Testing

@testable import Benchside

@MainActor struct SpotTests {
    private let shelf = ItemKeeper(store: FakeItemStore<Stock>())
    private let book: LocationBook
    private let fridge = Location(name: "4 °C fridge", kind: .fridge)
    private let box: Location
    private let rack: Location
    private let kan: Stock
    private let amp: Stock
    private let c4 = Well(row: 2, column: 3)
    private let a1 = Well(row: 0, column: 0)

    init() throws {
        box = Location(name: "Box A", inside: fridge.id, kind: .box, grid: GridShape(rows: 9, columns: 9))
        rack = Location(name: "Rack", kind: .rack, grid: GridShape(rows: 4, columns: 6))
        let strength = try LabelConcentration(50, .milligramsPerMilliliter)
        kan = Stock(name: "Kan", concentration: strength, location: box.id, spot: c4)
        amp = Stock(name: "Amp", concentration: strength, location: box.id, spot: a1)
        book = LocationBook(keeper: ItemKeeper(store: FakeItemStore<Location>()), holders: [shelf])
        for place in [fridge, box, rack] { book.put(place) }
        for bottle in [kan, amp] { shelf.put(bottle) }
    }

    private func spot(_ stock: Stock) -> Place? { shelf[stock.id]?.place }

    // MARK: Names

    @Test func aSpotIsNamedWithItsBox() {
        #expect(book.list.label(kan.place) == "C4, Box A, 4 °C fridge")
        #expect(StockText(places: book.list).label(kan).contains("C4, Box A, 4 °C fridge"))
        // Not a spot the box has, so it is not shown.
        #expect(book.list.label(Place(box.id, Well(row: 12, column: 0))) == "Box A, 4 °C fridge")
        #expect(book.list.label(Place(fridge.id, c4)) == "4 °C fridge")
    }

    // MARK: Moving

    @Test func anotherLocationClearsTheSpot() {
        var moved = kan
        moved.location = rack.id
        #expect(moved.spot == nil)
        moved.place = Place(box.id, a1)
        #expect(moved.location == box.id && moved.spot == a1)
        moved.place = Place(nil, a1)
        #expect(moved.spot == nil)
    }

    @Test func aFreeSpotTakesItAndUndoPutsItBack() throws {
        let free = Place(box.id, Well(row: 0, column: 1))
        let undo = try book.move(kan.id, to: free)
        #expect(spot(kan) == free)
        #expect(book.nextFree(in: box.id) == Well(row: 0, column: 2))
        undo()
        #expect(shelf[kan.id] == kan)
    }

    /// "Move it" on the bottle's page. The open form follows, so Save cannot put it back.
    @Test func movingFromItsOwnPageTakesTheFormAlong() throws {
        var draft = StockDraft(kan)
        draft.note = "door"
        var places: [Place] = []
        let c5 = Place(box.id, Well(row: 2, column: 4))
        let offer = try #require(book.movingNow(kan, to: c5) { places.append($0) })
        #expect(spot(kan) == c5 && places == [c5] && offer.words.contains("C5"))
        draft.place = try #require(places.last)
        #expect(try draft.stock(among: shelf.items).place == c5)
        offer.undo()
        #expect(spot(kan) == kan.place && places == [c5, kan.place])
        // The same spot again is no move, so there is nothing to undo.
        #expect(book.movingNow(kan, to: kan.place) { places.append($0) } == nil)
        #expect(places.count == 2)
    }

    @Test func twoThingsNeverShareASpot() throws {
        #expect(throws: LocationBook.SpotProblem.taken(amp.id)) { try book.move(kan.id, to: amp.place) }
        #expect(throws: LocationBook.SpotProblem.noSuchSpot) { try book.move(kan.id, to: Place(rack.id, Well(row: 8, column: 8))) }
        #expect(throws: LocationBook.SpotProblem.noSuchSpot) { try book.move(kan.id, to: Place(fridge.id, a1)) }
        #expect(shelf[kan.id] == kan && shelf[amp.id] == amp)
        // Its own spot is not taken.
        try book.move(kan.id, to: kan.place)
        #expect(shelf[kan.id] == kan)
    }

    @Test func twoCanSwapEvenBetweenBoxes() throws {
        try book.move(amp.id, to: Place(rack.id, a1))
        let undo = try book.trade(kan.id, to: Place(rack.id, a1))
        #expect(spot(kan) == Place(rack.id, a1) && spot(amp) == kan.place)
        undo()
        #expect(spot(kan) == kan.place && spot(amp) == Place(rack.id, a1))
    }

    @Test func withoutASpotToGiveTheOtherOneStaysInTheBox() throws {
        try book.move(kan.id, to: Place(fridge.id))
        let undo = try book.trade(kan.id, to: amp.place)
        #expect(spot(kan) == amp.place && spot(amp) == Place(box.id))
        #expect(book.loose(in: box.id) == [amp.id])
        undo()
        #expect(spot(kan) == Place(fridge.id) && spot(amp) == amp.place)
    }

    @Test func aNewBottleCanTakeASpotToo() {
        #expect(book.makeRoom(at: kan.place, for: UUID(), from: nil) == Place(box.id))
        #expect(spot(kan) == Place(box.id))
    }

    @Test func undoNeverPushesAnythingOut() throws {
        let undo = try book.move(kan.id, to: Place(box.id, Well(row: 5, column: 5)))
        try book.move(amp.id, to: kan.place)
        undo()
        #expect(spot(amp) == kan.place && spot(kan) == Place(box.id))
    }

    @Test func undoAfterDeletingABottleDoesNotDoubleUp() throws {
        let offer = shelf.delete(kan, book: book)
        try book.move(amp.id, to: kan.place)
        offer.undo()
        #expect(spot(amp) == kan.place && spot(kan) == Place(box.id))
    }

    // MARK: Changing the box

    @Test func movingOrRenamingABoxKeepsWhatIsInIt() throws {
        var draft = LocationDraft(box)
        draft.name = "Primers"
        draft.inside = nil
        draft.grid = GridShape(rows: 10, columns: 10)
        book.put(try draft.location(in: book.list, filled: Set(book.filled(in: box.id).keys)))
        #expect(shelf.items == [kan, amp])
        #expect(book.list.label(kan.place) == "C4, Primers")
    }

    @Test func aSizeThatLosesAFilledSpotIsRefused() throws {
        let filled = Set(book.filled(in: box.id).keys)
        var draft = LocationDraft(box)
        draft.grid = GridShape(rows: 3, columns: 4)
        #expect(try draft.location(in: book.list, filled: filled).grid == draft.grid)
        draft.grid = GridShape(rows: 3, columns: 3)
        #expect(throws: LocationDraft.Problem.losesSpots([c4])) { try draft.location(in: book.list, filled: filled) }
        // A shelf has no spots at all.
        draft.kind = .shelf
        #expect(throws: LocationDraft.Problem.losesSpots([a1, c4])) { try draft.location(in: book.list, filled: filled) }
        #expect(try draft.location(in: book.list).grid == nil)
    }

    @Test func deletingABoxKeepsTheThingsAndUndoBringsBackTheirSpots() {
        let undo = book.remove(box.id)
        #expect(spot(kan) == Place() && spot(amp) == Place())
        undo()
        #expect(shelf.items == [kan, amp])
        let other = book.remove(box.id, movingThingsTo: rack.id)
        #expect(spot(kan) == Place(rack.id))
        other()
        #expect(shelf.items == [kan, amp])
    }

    @Test func aFullBoxHasNoNextSpot() {
        var tiny = rack
        tiny.grid = GridShape(rows: 1, columns: 1)
        book.put(tiny)
        #expect(book.nextFree(in: rack.id) == a1)
        #expect(throws: Never.self) { try book.move(kan.id, to: Place(rack.id, a1)) }
        #expect(book.nextFree(in: rack.id) == nil && book.nextFree(in: fridge.id) == nil)
    }

    @Test func twoInOneSpotInTheFileBothStayInSight() {
        var twin = amp
        twin.spot = c4
        shelf.put(twin)
        #expect(book.filled(in: box.id) == [c4: kan.id])
        #expect(book.loose(in: box.id) == [amp.id])
    }

    @Test func aSizeIsRememberedAsText() {
        #expect(GridShape(text: GridShape(rows: 8, columns: 12).text) == GridShape(rows: 8, columns: 12))
        for bad in ["", "9", "0x9", "99x9", "axb"] { #expect(GridShape(text: bad) == nil) }
    }
}

/// Rows exactly as the version before kinds and spots (b7968b8) wrote them.
@MainActor struct OldLocationFileTests {
    private let fridge = #"{"name":"Fridge","used":788000000,"id":"5091BE2F-B6F0-44FA-8D67-00A9DE165AA7"}"#
    private let box = #"{"name":"Box A","inside":"5091BE2F-B6F0-44FA-8D67-00A9DE165AA7","id":"F96BFB45-1ACA-4DE3-A262-BCB76AF6B61B"}"#
    private let bottle = #"{"note":"door","location":"F96BFB45-1ACA-4DE3-A262-BCB76AF6B61B","concentration":{"unit":"mg\/mL","number":50},"id":"37CF6E7B-B061-4983-A739-F27F75732925","made":{"day":20,"month":12,"year":2026},"initials":"AT","name":"Kan"}"#

    private func load<Item: Codable & Identifiable & Sendable>(_ rows: [String], from file: ItemFile) throws -> SavedItems<Item>
    where Item.ID == UUID {
        let container = try file.container(inMemory: true)
        let context = ModelContext(container)
        for (index, row) in rows.enumerated() {
            context.insert(StoredItem(id: UUID(), created: Date(timeIntervalSince1970: Double(index)), data: Data(row.utf8)))
        }
        try context.save()
        return try ItemStore<Item>(container: container).load()
    }

    @Test func oldLocationsAndBottlesOpenUnchanged() throws {
        let places: SavedItems<Location> = try load([fridge, box], from: .locations)
        #expect(places.unreadable == 0 && places.items.map(\.name) == ["Fridge", "Box A"])
        #expect(places.items.allSatisfy { $0.kind == nil && $0.grid == nil })
        let bottles: SavedItems<Stock> = try load([bottle], from: .stocks)
        let kan = try #require(bottles.items.first)
        #expect(bottles.unreadable == 0 && kan.spot == nil && kan.location == places.items[1].id)
        #expect(LocationList(places.items).label(kan.place) == "Box A, Fridge")
        #expect(kan.initials == "AT" && kan.note == "door" && kan.made == CalendarDay(year: 2026, month: 12, day: 20))
    }

    /// Saving one again writes nothing new, so the file stays as it was.
    @Test func anOldRowIsWrittenBackTheSame() throws {
        func fields(_ data: Data) throws -> NSDictionary { try #require(JSONSerialization.jsonObject(with: data) as? NSDictionary) }
        let old = Data(bottle.utf8)
        #expect(try fields(JSONEncoder().encode(JSONDecoder().decode(Stock.self, from: old))) == fields(old))
        let place = Data(box.utf8)
        #expect(try fields(JSONEncoder().encode(JSONDecoder().decode(Location.self, from: place))) == fields(place))
    }

    @Test func aKindFromANewerVersionStillOpens() throws {
        let row = #"{"id":"0B0E3B1C-3C1B-4E0B-9D53-0A4D1C6F2A04","name":"Dewar","kind":"dewar"}"#
        #expect(try JSONDecoder().decode(Location.self, from: Data(row.utf8)).kind == .other)
    }
}

struct SpotWordsTests {
    @Test func aSpotIsSpokenWithWhatIsInIt() {
        let well = Well(row: 2, column: 3)
        #expect(LocationText().spot(well, holding: "Kan") == "C4, Kan")
        #expect(LocationText().spot(well, holding: nil) == "C4, " + Copy.text("place.spot.empty"))
    }

    @Test func theTrailGoesFromTheOutsideIn() {
        let fridge = Location(name: "4 °C fridge")
        let box = Location(name: "Box A", inside: fridge.id, kind: .box, grid: GridShape(rows: 9, columns: 9))
        let list = LocationList([box, fridge])
        #expect(list.trail(Place(box.id, Well(row: 2, column: 3))) == "4 °C fridge > Box A > C4")
        #expect(list.trail(Place()) == "")
    }

    @Test(arguments: [
        ("Kan", ["Kan"], "Kan"), ("Ampicillin", ["Ampicil"], "Amp"), ("Primer 12", ["Primer", "12"], "P12"),
        ("Primer 13", ["Primer", "13"], "P13"), ("Buffer A", ["Buffer", "A"], "BA"), (" Tris ", ["Tris"], "Tri"),
        ("Long sample name 16", ["Long", "16"], "L16"), ("Loading dye", ["Loading", "dye"], "Loa"), ("", [], ""),
    ])
    func aCapKeepsWhatTellsTwoApart(name: String, lines: [String], tiny: String) {
        #expect(CapName.lines(name) == lines)
        #expect(CapName.tiny(name) == tiny)
    }

    @Test func aNameKeepsItsColor() {
        #expect(CapName.color("Kan", of: 6) == CapName.color("kan", of: 6))
        #expect((0..<6).contains(CapName.color("", of: 6)))
    }

    @Test func anOldLocationAsksWhatItIsUntilAnyAnswer() throws {
        let old = try JSONDecoder().decode(Location.self, from: Data(#"{"id":"\#(UUID())","name":"Box A"}"#.utf8))
        #expect(old.asksKind)
        let list = LocationList([old])
        for kind in LocationKind.allCases {
            var draft = LocationDraft(old)
            draft.kind = kind
            let answered = try draft.location(in: list)
            #expect(!answered.asksKind && answered.id == old.id && answered.name == old.name)
        }
    }
}
