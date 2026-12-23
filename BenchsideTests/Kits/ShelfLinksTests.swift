import Foundation
import Lexicon
import Testing

@testable import Benchside

/// What one list on the shelf hands to the next. The names are made up.
@MainActor struct ShelfLinksTests {
    private let us = Locale(identifier: "en_US")
    private let lexicon: LabLexicon
    private let shelf = ItemKeeper(store: FakeItemStore<Stock>())
    private let lab = LabThings(inMemory: true)
    private let book: LocationBook
    private let box = Location(name: "Box A", kind: .box, grid: GridShape(rows: 9, columns: 9))
    private let day: CalendarDay

    init() throws {
        lexicon = try .bundled()
        day = try #require(CalendarDay(year: 2026, month: 12, day: 23))
        book = LocationBook(keeper: ItemKeeper(store: FakeItemStore<Location>()), holders: [shelf, lab.kits])
        book.put(box)
    }

    private func bottle(_ spot: Well? = nil) throws -> Stock {
        let stock = Stock(
            name: "Example A", concentration: try LabelConcentration(50, .milligramsPerMilliliter), note: "lot 1", location: box.id, spot: spot,
            made: day, expires: day.adding(30))
        shelf.put(stock)
        return stock
    }

    // MARK: Filled-in labels

    @Test func aStrengthInTheNameGoesOnTheLabel() {
        let buffer = StockDraft(called: "10X Example buffer", initials: "AT")
        #expect(buffer.name == "Example buffer" && buffer.number == "10" && buffer.unit == .fold && buffer.initials == "AT" && buffer.made == .today)
        for plain in ["Example buffer", "Buffer 2", "10% Example salt"] {
            let draft = StockDraft(called: plain, initials: nil)
            #expect(draft.number.isEmpty, "\(plain): nobody said a concentration that is clear")
        }
    }

    /// By hand: 50 mg/mL to 5 mg/mL in 10 mL takes 1 mL, and the new tube is 5 mg/mL.
    @Test func aDilutionIsANewBottle() throws {
        var form = CalculatorForm(.dilution)
        form.use(try bottle(), locale: us)
        form.setText("5", for: .targetConcentration)
        form.setText("10", for: .finalVolume)
        let made = try #require(form.madeBottle(initials: "AT"))
        #expect(made.name == "Example A" && made.number == "5" && made.unit.rawValue == form.unit(form.lines[1])?.symbol)
        #expect(made.note.isEmpty && made.place == Place() && made.expires == nil, "Those belong to the old bottle.")
        #expect(CalculatorForm(.antibiotic).madeBottle(initials: nil) == nil)
    }

    // MARK: Recipes

    /// By hand: 5 mg/mL in 100 mL is 500 mg, which is 10 mL at 50 mg/mL.
    @Test func whatWasMadeIsWrittenDown() throws {
        let kan = try bottle()
        let recipe = Recipe(name: "Test mix", volume: Volume(100, .milliliters), parts: [
            .init(name: "Example A", amount: .concentration(try LabelConcentration(5, .milligramsPerMilliliter))),
            .init(name: "Nowhere", amount: .concentration(try LabelConcentration(1, .millimolar))),
            .init(name: "Salt", amount: .mass(Mass(2, .grams))),
        ])
        let half = Volume(50, .milliliters)
        let record = lab.check(recipe, making: half, shelf: shelf, lexicon: lexicon).made(half) { $0.name }
        #expect(record.results.map(\.name) == ["Example A", "Nowhere", "Salt"])
        #expect(close(try #require(record.results[0].value.quantity as? Volume), Volume(5, .milliliters)) && record.results[0].source == kan.name)
        #expect(record.results[1].field == .finalConcentration && record.results[1].source == nil, "No bottle, so no volume is made up.")
        #expect(close(try #require(record.results[2].value.quantity as? Mass), Mass(1, .grams)))
        // With a second bottle that works, nobody said which one it was.
        shelf.put(Stock(name: "Example A", concentration: try LabelConcentration(100, .milligramsPerMilliliter)))
        let either = lab.check(recipe, making: half, shelf: shelf, lexicon: lexicon).made(half) { $0.name }
        #expect(either.results[0].field == .finalConcentration && either.results[0].source == nil)
    }

    @Test(arguments: [false, true]) func aBatchCanBeTakenBack(isInSession: Bool) throws {
        let log = SessionLog(sessions: FakeItemStore(), notes: FakeItemStore())
        if isInSession { log.start() }
        log.writeNote("First")
        let recipe = Recipe(name: "Test mix", volume: Volume(100, .milliliters), parts: [.init(name: "Salt", amount: .mass(Mass(2, .grams)))])
        let record = lab.check(recipe, shelf: shelf, lexicon: lexicon).made(recipe.volume) { $0.name }
        let id = try #require(log.keepEntry(LoggedCalculation(record, reagent: recipe.name)))
        #expect(log.entry(id) != nil)
        log.takeBack(id)
        #expect(log.entry(id) == nil && log.removed == nil, "The Notebook offers no second Undo.")
    }

    // MARK: Running low

    @Test func theNewBottleGoesWhereTheOldOneWas() throws {
        let spot = Well(row: 2, column: 3)
        let old = try bottle(spot)
        let item = try #require(lab.runningLow(old.name, on: day, from: old))
        // The old one still stands in its spot.
        var next = try #require(lab.nextBottle(for: item, shelf: shelf, book: book, initials: "AT"))
        #expect(next.id == nil && next.name == "Example A" && next.number == "50" && next.place == Place(box.id))
        #expect(next.note.isEmpty && next.expires == nil && next.made == .today && next.initials == "AT")
        // Thrown out, so its spot is free.
        shelf.remove(old.id)
        next = try #require(lab.nextBottle(for: item, shelf: shelf, book: book, initials: nil))
        #expect(next.place == Place(box.id, spot))
        // Something else is there now, and then the box is gone.
        lab.kits.put(ReagentKit(name: "Example kit", location: box.id, spot: spot))
        #expect(lab.nextBottle(for: item, shelf: shelf, book: book, initials: nil)?.place == Place(box.id))
        _ = book.remove(box.id)
        #expect(lab.nextBottle(for: item, shelf: shelf, book: book, initials: nil)?.place == Place())
    }

    @Test func otherThingsOfferNoBottle() throws {
        let tips = try #require(lab.runningLow("Tips", on: day))
        #expect(lab.nextBottle(for: tips, shelf: shelf, book: book, initials: nil) == nil)
        let old = Data(#"{"id":"6F1A3C52-6C0B-4B0E-9C55-0B0E6E0D4A11","name":"Tips","day":\#(String(decoding: try JSONEncoder().encode(day), as: UTF8.self))}"#.utf8)
        #expect(try JSONDecoder().decode(LowItem.self, from: old).bottle == nil)
    }

    // MARK: Kits in locations

    @Test func aKitFromBeforeHasNoLocation() throws {
        let old = Data(#"{"id":"6F1A3C52-6C0B-4B0E-9C55-0B0E6E0D4A11","name":"Old kit","setup":[]}"#.utf8)
        #expect(try JSONDecoder().decode(ReagentKit.self, from: old).place == Place())
    }

    @Test func aKitTakesASpotLikeABottle() throws {
        let spot = Well(row: 0, column: 0)
        var draft = KitDraft(ReagentKit(name: "Example kit"))
        draft.place = Place(box.id, spot)
        let kit = try draft.kit()
        lab.kits.put(kit)
        #expect(KitDraft(kit).place == kit.place && book.count(in: box.id) == 1)
        #expect(book.occupant(of: kit.place, besides: nil) == kit.id)
        #expect(PlacedThings(shelf: shelf, lab: lab).name(kit.id) == "Example kit")
        #expect(KitText(places: book.list).label(kit).contains("Box A"))
        // Deleted, its spot taken by a bottle, and brought back.
        let offer = lab.delete(kit, book: book)
        let kan = try bottle(spot)
        offer.undo()
        #expect(lab.kits[kit.id]?.place == Place(box.id) && shelf[kan.id]?.spot == spot)
        // And the other way round.
        let back = shelf.delete(kan, book: book)
        lab.kits.put(kit)
        back.undo()
        #expect(shelf[kan.id]?.place == Place(box.id) && lab.kits[kit.id]?.spot == spot)
    }

    @Test func whatIsInTheBoxNamesTheKit() throws {
        lab.kits.put(ReagentKit(name: "Example kit", location: box.id))
        let profile = ProfileKeeper(defaults: try #require(UserDefaults(suiteName: "links.\(UUID())")))
        let handler = ShelfHandler(shelf: shelf, book: book, profile: profile, lexicon: lexicon, kits: lab.kits)
        guard case .thing(let ask) = IntentParser(lexicon: lexicon).parse("what's in box A").intent else { Issue.record("Not heard."); return }
        _ = handler.plan(ask)
        #expect(try handler.carryOut(ask).message.contains("Example kit"))
    }

    @Test func pastedKitsGoInTheirLocations() throws {
        _ = try bottle(Well(row: 0, column: 0))
        let job = PasteJob.kits(lab, book: book)
        let text = "Name\tLocation\tSpot\nExample kit\tBox A\tA1\nAnother kit\tBox A\tA2\nThird kit\tShelf 9\t"
        let plan = PastePlan(PasteSheet(text, kind: .kits), shelf: job.shelf())
        #expect(plan.items[0].notices == [.spotTaken("A1")])
        let undo = try #require(job.save(plan))
        #expect(lab.kits.items.map { book.list.label($0.place) } == ["Box A", "A2, Box A", "Shelf 9"])
        undo()
        #expect(lab.kits.items.isEmpty && book.list.all.map(\.name) == ["Box A"])
    }

    // MARK: Rows

    @Test func theThawLimitShowsOnlyIfThePersonSetOne() throws {
        var kan = try bottle().thawed(on: day)
        #expect(ThawText().row(kan) == nil)
        kan.thawLimit = 3
        #expect(ThawText().row(kan) == "Thawed 1 of 3 times")
    }

    @Test(arguments: BenchTool.allCases) func everyToolHasAName(tool: BenchTool) { #expect(Copy.lookup("tool.\(tool.rawValue)") != nil) }
}
