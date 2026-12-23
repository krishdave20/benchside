import Foundation
import Testing

@testable import Benchside

/// From pasted text to what would be saved. Names and numbers are made up.
struct PastePlanTests {
    private let today: CalendarDay
    private let freezer = Location(name: "Freezer 2", kind: .freezer)
    private let box: Location
    private let other = Location(name: "Freezer 3", kind: .freezer)
    private var shelf: PasteShelf

    init() throws {
        today = try #require(CalendarDay(year: 2026, month: 12, day: 23))
        box = Location(name: "Box A", inside: freezer.id, kind: .box, grid: GridShape(rows: 9, columns: 9))
        shelf = PasteShelf(places: LocationList([freezer, box, other]), opened: "Opened", today: today)
    }

    private func stock(_ item: PastePlan.Item?) throws -> Stock {
        guard case .stock(let stock)? = item?.thing else { throw CocoaError(.featureUnsupported) }
        return stock
    }

    private func bottle(_ name: String, _ place: Place = Place(), note: String? = nil) throws -> Stock {
        Stock(name: name, concentration: try LabelConcentration(50, .milligramsPerMilliliter), note: note, location: place.location, spot: place.spot)
    }

    // MARK: Stocks

    @Test func aTableBecomesBottles() throws {
        let sheet = PasteSheet(
            "Expiry\tName\tConc. (mg/mL)\tLocation\tSpot\tMade\tInitials\tSupplier\tNotes\n2027-06-01\tExample A\t50\tbox a\tc4\t3 Dec 2026\tSE\tExample Co\tkeep dark",
            kind: .stocks)
        let plan = PastePlan(sheet, shelf: shelf)
        let made = try stock(plan.ready.first)
        let label = try LabelConcentration(50, .milligramsPerMilliliter)
        #expect(made.name == "Example A" && made.concentration == label)
        #expect(made.place == Place(box.id, Well(row: 2, column: 3)) && made.initials == "SE")
        #expect(made.made == CalendarDay(year: 2026, month: 12, day: 3) && made.expires == CalendarDay(year: 2027, month: 6, day: 1))
        #expect(made.note == "Supplier: Example Co; keep dark")
        #expect(plan.items.count == 1 && plan.items[0].notices.isEmpty && plan.newPlaces.isEmpty)
    }

    /// Nothing that was pasted disappears, whatever is wrong with it.
    @Test func whatCannotBeUsedGoesInTheNote() throws {
        let sheet = PasteSheet(
            "Name\tConcentration\tLocation\tSpot\tMade\tExpires\nExample A\t10X\tFreezer 2\tK12\t03/04/2026\tJune 2027\nExample B\t10X\t\t\t2027-01-01\t",
            kind: .stocks)
        let plan = PastePlan(sheet, shelf: shelf)
        let made = try stock(plan.items[0])
        #expect(made.made == nil && made.expires == nil && made.spot == nil && made.location == freezer.id)
        #expect(made.note == "Made: 03/04/2026; Expires: June 2027; Spot: K12")
        #expect(plan.items[0].notices == [.dayOpen("03/04/2026"), .notADay("June 2027"), .noSuchSpot("K12")])
        #expect(try stock(plan.items[1]).note == "Made: 2027-01-01" && plan.items[1].notices == [.notYet("2027-01-01")])
        #expect(plan.ready.count == 2, "None of this stops a bottle from being saved.")
    }

    @Test func dateOrderIsAskedOnceForTheWholeList() throws {
        var sheet = PasteSheet("Name\tConcentration\tMade\nExample A\t10X\t03/04/2026\nExample B\t10X\t05/06/2026", kind: .stocks)
        #expect(PastePlan(sheet, shelf: shelf).dayQuestion?.text == "03/04/2026")
        sheet.order = .dayFirst
        let plan = PastePlan(sheet, shelf: shelf)
        #expect(try plan.items.map { try stock($0).made } == [CalendarDay(year: 2026, month: 4, day: 3), CalendarDay(year: 2026, month: 6, day: 5)])
        #expect(plan.dayQuestion != nil, "The answer can still be changed.")
    }

    @Test func unitsAreAskedAndNeverFilledIn() throws {
        var sheet = PasteSheet("Name\tConcentration\nExample A\t50\nExample B\t10%\nExample C\t1,000 mM\nExample D\t\nExample E\t0 M\nExample F\t5 mM", kind: .stocks)
        let locale = Locale.autoupdatingCurrent
        try #require(locale.decimalSeparator == ".")
        var plan = PastePlan(sheet, shelf: shelf)
        #expect(plan.items.map(\.need) == [.unit(50), .percent(10), .unclear("1,000 mM"), nil, .notPositive, nil])
        #expect(plan.bareNumber == 50 && plan.barePercent == 10 && plan.ready.count == 2)
        #expect(try stock(plan.items[3]).concentration == nil && plan.items[3].notices == [.noStrength])
        sheet.unit = "µg/mL"
        sheet.percent = "% w/v"
        sheet.answer(3, .amount, "1000")
        sheet.answer(3, .unit, "mM")
        sheet.answer(4, .amount, "2")
        sheet.skip(5, true)
        plan = PastePlan(sheet, shelf: shelf)
        #expect(plan.waiting.isEmpty && plan.ready.count == 5)
        #expect(try plan.ready.map { try stock($0).concentration } == [
            try LabelConcentration(50, .microgramsPerMilliliter), try LabelConcentration(10, .percentWeightVolume), try LabelConcentration(1000, .millimolar),
            try LabelConcentration(2, .microgramsPerMilliliter), try LabelConcentration(5, .millimolar),
        ])
    }

    @Test func aWaitingBottleStillShowsWhereItGoes() {
        let plan = PastePlan(PasteSheet("Name\tConcentration\tLocation\nExample A\t50\tBox A", kind: .stocks), shelf: shelf)
        #expect(plan.items[0].thing == nil && plan.items[0].rest == ["Location: Box A"])
    }

    @Test func plainLinesWorkToo() throws {
        let plan = PastePlan(PasteSheet("# My list\n- 10X Example A\n- Example B (50 mg/mL), old\n- Example C", kind: .stocks), shelf: shelf)
        #expect(plan.items.map(\.name) == ["My list", "Example A", "Example B", "Example C"])
        #expect(plan.items[0].isSkipped && plan.waiting.isEmpty)
        #expect(try stock(plan.items[3]).concentration == nil && plan.items[3].notices == [.noStrength])
        #expect(try stock(plan.items[2]).note == "old")
    }

    @Test mutating func twinsArePointedOut() throws {
        shelf.stocks = [try bottle("Example A"), try bottle("Example B", note: "first")]
        let sheet = PasteSheet("Name\tConcentration\nexample a\t50 mg/mL\nExample B\t50 mg/mL\nExample C\t1 M\nExample C\t1 M", kind: .stocks)
        let plan = PastePlan(sheet, shelf: shelf)
        #expect(plan.items.map(\.notices) == [[.saved], [.similar], [], [.repeated]])
        #expect(plan.items.map(\.isReady) == [false, true, true, false] && plan.items.map(\.canAdd) == [false, true, true, false])
    }

    @Test mutating func aSpotIsNeverGivenTwice() throws {
        let first = Place(box.id, Well(row: 0, column: 0))
        shelf.stocks = [try bottle("Old", first)]
        shelf.box = box.id
        var sheet = PasteSheet("Spot\tName\tConc\nA1\tExample A\t1 M\nA2\tExample B\t1 M\nA2\tExample C\t1 M", kind: .stocks)
        var plan = PastePlan(sheet, shelf: shelf)
        #expect(plan.items.map(\.notices) == [[.spotTaken("A1")], [], [.spotTaken("A2")]])
        #expect(try plan.items.map { try stock($0).place } == [Place(box.id), Place(box.id, Well(row: 0, column: 1)), Place(box.id)])
        sheet.skip(sheet.table.rows[1].id, true)
        plan = PastePlan(sheet, shelf: shelf)
        #expect(try stock(plan.items[2]).spot == Well(row: 0, column: 1), "A skipped row leaves its spot free.")
    }

    @Test func locationsAreFoundOrMade() throws {
        var sheet = PasteSheet(
            "Name\tConc\tLocation\nA\t1 M\tFreezer 2 > Box A\nB\t1 M\tBox A, Freezer 2\nC\t1 M\tBox A C4\nD\t1 M\tFreezer 2 > Box B\nE\t1 M\tbox b\nF\t1 M\tFreezer 3 > Box A",
            kind: .stocks)
        var plan = PastePlan(sheet, shelf: shelf)
        let places = try plan.items.map { try stock($0).place }
        #expect(places[0] == Place(box.id) && places[1] == Place(box.id) && places[2] == Place(box.id, Well(row: 2, column: 3)))
        #expect(plan.newPlaces.map(\.name) == ["Box B", "Box A"] && plan.newPlaces.map(\.inside) == [freezer.id, other.id])
        #expect(places[3] == places[4] && places[3].location == plan.newPlaces[0].id && places[5].location == plan.newPlaces[1].id)
        #expect(plan.newPlaces.allSatisfy { $0.kind == nil }, "A name does not say what it is.")
        sheet.addsLocations = false
        plan = PastePlan(sheet, shelf: shelf)
        #expect(plan.newPlaces.isEmpty && plan.missingPlaces.count == 3)
        #expect(try stock(plan.items[3]).note == "Location: Freezer 2 > Box B" && plan.items[3].notices == [.noPlace("Freezer 2 > Box B")])
    }

    @Test mutating func aNameThatFitsTwoLocationsIsNotPicked() throws {
        shelf.places = LocationList([freezer, box, other, Location(name: "Box A", inside: other.id)])
        let plan = PastePlan(PasteSheet("Name\tConc\tLocation\nA\t1 M\tBox A\nB\t1 M\tBox A, Freezer 3", kind: .stocks), shelf: shelf)
        #expect(plan.items[0].notices == [.severalPlaces("Box A")] && plan.newPlaces.isEmpty)
        #expect(try stock(plan.items[0]).note == "Location: Box A")
        #expect(try stock(plan.items[1]).location != nil)
    }

    @Test func aBareNumberUnderBoxIsThatBox() throws {
        let plan = PastePlan(PasteSheet("Name\tConc\tBox\nA\t1 M\t7", kind: .stocks), shelf: shelf)
        #expect(plan.newPlaces.map(\.name) == ["Box 7"])
    }

    // MARK: Kits

    private func kits(_ text: String) -> [ReagentKit] {
        PastePlan(PasteSheet(text, kind: .kits), shelf: shelf).items.compactMap { if case .kit(let kit)? = $0.thing { kit } else { nil } }
    }

    @Test(arguments: [
        "- Example kit\n  - Buffer A\n  - Columns\n- Other kit", "# Example kit\nBuffer A\nColumns\n# Other kit",
        "Kit\tItem\nExample kit\tBuffer A\nExample kit\tColumns\nOther kit\t", "Kit,Contents\nExample kit,\"Buffer A\nColumns\"\nOther kit,",
        "| Kit | Component |\n|---|---|\n| Example kit | Buffer A |\n| | Columns |\n| Other kit | |",
    ])
    func whatIsUnderAKitIsInIt(text: String) {
        #expect(kits(text).map(\.name) == ["Example kit", "Other kit"])
        #expect(kits(text).map(\.contents) == [["Buffer A", "Columns"], nil])
    }

    @Test func aKitKeepsItsDaysAndTheRest() {
        let kit = kits("Name\tOpened\tExpires\tCatalog no.\nExample kit\t2026-12-01\t2027-03-01\tEX-1").first
        #expect(kit?.setup.map(\.text) == ["Opened"] && kit?.setup.first?.day == CalendarDay(year: 2026, month: 12, day: 1))
        #expect(kit?.expires == CalendarDay(year: 2027, month: 3, day: 1) && kit?.note == "Catalog no.: EX-1")
        let parts = kits("Kit\tItem\tExpires\tSize\nExample\tBuffer A\t2027-03-01\t50 mL\nExample\tEnzyme\t2027-01-01\t")
        #expect(parts.first?.contents == ["Buffer A (Size: 50 mL)", "Enzyme (Expires: 2027-01-01)"])
    }

    @Test mutating func aKitThatIsSavedStartsSkipped() {
        shelf.kits = [ReagentKit(name: "Example")]
        var sheet = PasteSheet("example kit\nOther", kind: .kits)
        #expect(PastePlan(sheet, shelf: shelf).ready.map(\.name) == ["Other"])
        sheet.skip(0, false)
        #expect(PastePlan(sheet, shelf: shelf).ready.count == 2, "A second box of it is fine.")
    }

    // MARK: Lists of names

    @Test mutating func theRunningLowList() {
        shelf.low = [LowItem(name: "Gloves", day: today)]
        let sheet = PasteSheet("- [ ] Tips\n- [x] Agarose\n- [ ] gloves\n- [ ] tips", kind: .low)
        let plan = PastePlan(sheet, shelf: shelf)
        #expect(plan.ready.map(\.name) == ["Tips"])
        #expect(plan.items.map(\.notices) == [[], [.ticked], [.saved], [.repeated]])
        let table = PastePlan(PasteSheet("Item\tQuantity\tLink\nTips\t3 boxes\texample", kind: .low), shelf: shelf)
        guard case .low(let item)? = table.items[0].thing else { Issue.record("No item."); return }
        #expect(item.note == "Quantity: 3 boxes; Link: example" && item.day == today)
    }

    @Test func wordsKeepTheirOtherColumns() {
        let plan = PastePlan(PasteSheet("Task\tDue\nCall Example Co\tFriday\nWrite\t", kind: .words), shelf: shelf)
        #expect(plan.items.map(\.thing) == [.words("Call Example Co (Due: Friday)"), .words("Write")])
    }

    // MARK: Locations

    private func made(_ plan: PastePlan) -> [Location] {
        plan.newPlaces + plan.ready.compactMap { if case .location(let place)? = $0.thing { place } else { nil } }
    }

    @Test func locationsGoInsideEachOther() throws {
        let plan = PastePlan(PasteSheet("- Freezer 2\n  - Box A\n  - Box B\n- Room 9\n  - Shelf 1", kind: .locations), shelf: shelf)
        #expect(plan.items.map(\.notices) == [[.saved], [.saved], [], [], []])
        let new = made(plan)
        #expect(new.map(\.name) == ["Box B", "Room 9", "Shelf 1"] && new[0].inside == freezer.id && new[2].inside == new[1].id)
    }

    @Test func aTableOfLocationsCanBeInAnyOrder() throws {
        let sheet = PasteSheet(
            "Name\tInside\tType\tSize\tOwner\nBox 1\tDrawer 1\tBox\t10x10\tSE\nDrawer 1\tFreezer 9\tdrawer\t\t\nRack 1\tFreezer 2\track\t8 x 12\t\nBox 2\t\tcryobox\t9x9\t", kind: .locations)
        let plan = PastePlan(sheet, shelf: shelf)
        let new = Dictionary(uniqueKeysWithValues: made(plan).map { ($0.name, $0) })
        #expect(new["Box 1"]?.inside == new["Drawer 1"]?.id && new["Drawer 1"]?.inside == new["Freezer 9"]?.id && new["Freezer 9"] != nil)
        #expect(new["Box 1"]?.grid == GridShape(rows: 10, columns: 10) && new["Drawer 1"]?.kind == .shelf)
        #expect(new["Rack 1"]?.inside == freezer.id && new["Rack 1"]?.grid == nil, "12 x 8 or 8 x 12?")
        #expect(plan.items[2].notices == [.size("8 x 12")] && plan.items[3].notices == [.kind("cryobox"), .size("9x9")])
        #expect(plan.items[0].leftOut == ["Owner: SE"], "A location has no note, so it is listed.")
    }

    @Test func aLoopOfLocationsStopsSomewhere() {
        let plan = PastePlan(PasteSheet("Name\tInside\nBox 1\tBox 2\nBox 2\tBox 1\nBox 3\tBox 3", kind: .locations), shelf: shelf)
        let all = LocationList(shelf.places.all + made(plan))
        for place in all.all { #expect(place.inside != place.id && all.path(to: place.inside).allSatisfy { $0.id != place.id }) }
    }

    // MARK: Recipes, mixes and plates

    @Test func ingredientsNeedAnAmountAndAUnit() {
        let plan = PastePlan(PasteSheet("Example A 150 mM\n5 mL Example B\nExample C 10 g\nwater", kind: .ingredients), shelf: shelf)
        #expect(plan.items.map(\.thing) == [
            .part(name: "Example A", number: 150, unit: "mM"), .part(name: "Example B", number: 5, unit: "mL"),
            .part(name: "Example C", number: 10, unit: "g"), nil,
        ])
        #expect(plan.waiting.map(\.need) == [.amount])
        let mix = PastePlan(PasteSheet("Reagent\t1X (µL)\tStock\nExample A\t12.5\t2X\nExample B\t0.5\t", kind: .mix), shelf: shelf)
        #expect(mix.ready.map(\.thing) == [.part(name: "Example A", number: 12.5, unit: "µL"), .part(name: "Example B", number: 0.5, unit: "µL")])
        #expect(mix.items[0].leftOut == ["Stock: 2X"])
    }

    @Test mutating func samplesFindTheirWells() {
        shelf.grid = GridShape(rows: 8, columns: 12)
        shelf.taken = [Well(row: 0, column: 0)]
        let plan = PastePlan(PasteSheet("Well\tSample\nA1\tOne\nA2\tOne\nA3\tTwo\nH13\tTwo\nA3\tThree", kind: .samples), shelf: shelf)
        #expect(plan.items.map(\.thing) == [
            .sample(name: "One", wells: [Well(row: 0, column: 1)]), .sample(name: "Two", wells: [Well(row: 0, column: 2)]), .sample(name: "Three", wells: []),
        ])
        #expect(plan.items.map(\.notices) == [[.spotTaken("A1")], [.noSuchSpot("H13")], [.spotTaken("A3")]])
    }

    /// Every word of the text is on a thing, in what was left out, or still on screen as a question.
    @Test(arguments: PasteKind.allCases) func noWordDisappears(kind: PasteKind) {
        let text = "Name\tAlpha\tAmount\tLocation\tExpires\nZed\tbravo\tcharlie\tdelta\techo\nYak\t\t10X\tfoxtrot > golf\t03/04/26"
        let sheet = PasteSheet(text, kind: kind)
        let plan = PastePlan(sheet, shelf: shelf)
        let shown = String(describing: plan) + sheet.leftOutColumns.compactMap(\.title).joined()
        for word in ["Zed", "Yak", "bravo", "charlie", "delta", "echo", "foxtrot", "golf", "03/04/26", "10"] {
            #expect(shown.contains(word), "\(kind): \(word)")
        }
    }
}
