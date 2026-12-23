import Foundation
import Testing

@testable import Benchside

/// Saving a pasted list, and taking it back.
@MainActor struct PasteJobTests {
    private let shelf = ItemKeeper(store: FakeItemStore<Stock>())
    private let lab = LabThings(inMemory: true)
    private let book: LocationBook

    init() { book = LocationBook(keeper: ItemKeeper(store: FakeItemStore<Location>()), holders: [shelf, lab.kits]) }

    private func save(_ text: String, _ job: PasteJob) -> (@MainActor () -> Void)? {
        job.save(PastePlan(PasteSheet(text, kind: job.kind), shelf: job.shelf()))
    }

    @Test func bottlesAndTheirNewLocationsCanBeTakenBack() throws {
        let text = "Name\tConcentration\tLocation\nExample A\t10X\tFreezer 9 > Box 1\nExample B\t10X\tFreezer 9"
        let undo = try #require(save(text, .stocks(shelf, book: book)))
        #expect(shelf.items.count == 2 && Set(book.list.all.map(\.name)) == ["Freezer 9", "Box 1"])
        undo()
        #expect(shelf.items.isEmpty && book.list.all.isEmpty)
    }

    @Test func undoLeavesALocationThatIsUsed() throws {
        let undo = try #require(save("Name\tConcentration\tLocation\nExample A\t10X\tFreezer 9 > Box 1\nExample B\t10X\tBox 2", .stocks(shelf, book: book)))
        let box = try #require(book.list.all.first { $0.name == "Box 1" })
        shelf.put(Stock(name: "Mine", concentration: try LabelConcentration(1, .molar), location: box.id))
        undo()
        #expect(shelf.items.map(\.name) == ["Mine"] && Set(book.list.all.map(\.name)) == ["Freezer 9", "Box 1"])
    }

    @Test func bottlesPastedInABoxGoInIt() throws {
        let box = Location(name: "Box 1", kind: .box, grid: GridShape(rows: 9, columns: 9))
        book.put(box)
        _ = save("Name\tConcentration\tSpot\nExample A\t10X\tB2", .stocks(shelf, book: book, box: box.id))
        #expect(shelf.items.first?.place == Place(box.id, Well(row: 1, column: 1)))
    }

    @Test func locationsKeepTheirOrderInside() throws {
        let undo = try #require(save("- Room 9\n  - Shelf 1\n    - Box 1", .locations(book)))
        let box = try #require(book.list.all.first { $0.name == "Box 1" })
        #expect(book.list.path(to: box.id).map(\.name) == ["Box 1", "Shelf 1", "Room 9"])
        undo()
        #expect(book.list.all.isEmpty)
    }

    @Test func kitsAndLowThings() throws {
        let kits = try #require(save("- Example kit\n  - Buffer A", .kits(lab, book: book)))
        #expect(lab.kits.items.first?.contents == ["Buffer A"])
        kits()
        let low = try #require(save("Item\tQuantity\nTips\t3 boxes", .low(lab)))
        #expect(lab.kits.items.isEmpty && lab.low.items.first?.note == "Quantity: 3 boxes")
        low()
        #expect(lab.low.items.isEmpty)
    }

    @Test func partsAndSamples() throws {
        let part = try #require(RecipeDraft.Part(pasted: "Example A", 150, "mM"))
        #expect(part.unit?.symbol == "mM" && NumberEntry.read(part.number) == 150)
        for unit in PasteKind.ingredients.units { #expect(RecipeDraft.Part(pasted: "Example", 1, unit) != nil, "\(unit)") }
        #expect(NumberEntry.read(try #require(MixSheet.Reagent(pasted: "Example", 0.0125, "mL")).volume) == 12.5)
        #expect(NumberEntry.read(try #require(MixSheet.Reagent(pasted: "Example", 2.2, "mL")).volume) == 2200)

        var map = PlateMap(shape: GridShape(rows: 8, columns: 12))
        let undo = try #require(save("Well\tSample\nA1\tOne, new\nB1\tOne, new\nA2\tTwo", .samples({ map }) { map = $0 }))
        #expect(map.samples.map(\.name) == ["One, new", "Two"] && map.painted.count == 3)
        undo()
        #expect(map.samples.isEmpty && map.painted.isEmpty)
    }

    // MARK: The new parts of kits and low things

    @Test func aKitKeepsItsContentsAndNote() throws {
        let kit = ReagentKit(name: "Example kit", contents: ["Buffer A", "Columns"], note: "Catalog no.: EX-1")
        var draft = KitDraft(kit)
        #expect(draft.contents == "Buffer A\nColumns" && draft.note == "Catalog no.: EX-1")
        draft.contents = "- Buffer A\n- Enzyme\n"
        draft.note = " "
        let saved = try draft.kit()
        #expect(saved.contents == ["Buffer A", "Enzyme"] && saved.note == nil)
        #expect(KitText().details(kit) == ["Buffer A, Columns", "Catalog no.: EX-1"])
    }

    @Test func savedThingsFromBeforeStillOpen() throws {
        let kit = Data(#"{"id":"6F1A3C52-6C0B-4B0E-9C55-0B0E6E0D4A11","name":"Old kit","setup":[]}"#.utf8)
        #expect(try JSONDecoder().decode(ReagentKit.self, from: kit).contents == nil)
    }

    @Test func thePersonWhoOrdersSeesTheNote() {
        let list = LowList(items: [LowItem(name: "Tips", day: .today, note: "3 boxes"), LowItem(name: "Foil", day: .today)])
        #expect(list.note.hasSuffix("- Tips (3 boxes)\n- Foil"))
    }

    // MARK: Words

    @Test(arguments: PasteKind.allCases) func everyWordIsThere(kind: PasteKind) {
        let text = PasteText(kind: kind)
        let day = "03/04/2026"
        let needs: [PastePlan.Need] = [.name, .amount, .unit(5), .percent(5), .unclear("a"), .notPositive, .overOneHundredPercent]
        let notices: [PastePlan.Notice] = [
            .saved, .repeated, .similar, .noStrength, .ticked, .dayOpen(day), .notADay(day), .notYet(day), .spotTaken("A1"), .noSuchSpot("A1"), .severalPlaces("a"),
            .noPlace("a"), .size("a"), .kind("a"),
        ]
        let words = (kind.fields + [.leftOut]).map(text.field) + needs.map(text.need) + notices.map(text.notice) + [Copy.text("paste.columns.\(kind.rawValue)")]
        for words in words { #expect(!words.contains("paste.") && !words.contains("%@"), "\(words)") }
        for unit in kind.units { #expect(Copy.lookup("unit.\(unit).other") != nil, "\(unit)") }
    }
}
