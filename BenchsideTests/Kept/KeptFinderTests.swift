import Foundation
import Lexicon
import Testing

@testable import Benchside

struct LocationPhraseTests {
    private let fridge = Location(name: "4°C fridge")
    private let freezer = Location(name: "Freezer 2")
    private let cold = Location(name: "-80")
    private let door: Location
    private let boxA: Location
    private let boxB: Location
    private let otherA: Location
    private let list: LocationList

    init() {
        door = Location(name: "Door", inside: fridge.id)
        boxA = Location(name: "Box A", inside: freezer.id)
        boxB = Location(name: "Box B", inside: freezer.id)
        otherA = Location(name: "Box A", inside: cold.id)
        list = LocationList([fridge, freezer, cold, door, boxA, boxB, otherA])
    }

    @Test(arguments: [
        "the door of the 4 degree fridge", "door", "Door, 4°C fridge", "the four degree fridge door", "door in the 4 degree",
    ]) func theDoorIsFound(phrase: String) {
        #expect(list.matching(phrase) == [door])
    }

    @Test(arguments: ["freezer 2", "freezer two", "the freezer", "Freezer  2"]) func theFreezerIsNotItsBoxes(phrase: String) {
        #expect(list.matching(phrase) == [freezer])
    }

    @Test(arguments: ["minus eighty", "the -80", "minus 80", "−80"]) func aMinusCounts(phrase: String) {
        #expect(list.matching(phrase) == [cold])
    }

    @Test func aPlainEightyIsNotMinusEighty() { #expect(list.matching("80").isEmpty) }

    @Test func twoBoxesWithOneNameAreAQuestion() {
        #expect(list.matching("box A") == [boxA, otherA])
        #expect(list.matching("box a in freezer 2") == [boxA])
        #expect(list.matching("box A in the minus eighty") == [otherA])
        #expect(list.matching("a box in freezer 2") == [boxA, boxB])
    }

    @Test(arguments: ["", "the", "shelf", "box C", "door of freezer 2"]) func nothingIsGuessed(phrase: String) {
        #expect(list.matching(phrase).isEmpty)
    }
}

struct KeptFinderTests {
    private let freezer = Location(name: "Freezer 2")
    private let box: Location
    private let kan: Stock
    private let amp: Stock
    private let dye: Stock
    private let finder: KeptFinder

    init() throws {
        box = Location(name: "Box A", inside: freezer.id)
        func stock(_ name: String, _ location: UUID?, _ day: Int?) throws -> Stock {
            Stock(
                name: name, concentration: try LabelConcentration(50, .milligramsPerMilliliter), location: location,
                made: day.flatMap { CalendarDay(year: 2026, month: 12, day: $0) })
        }
        kan = try stock("Kan", box.id, 15)
        amp = try stock("amp", freezer.id, 21)
        dye = try stock("6X loading dye", nil, nil)
        finder = KeptFinder(stocks: [kan, amp, dye], places: LocationList([freezer, box]), lexicon: try .bundled())
    }

    @Test func aBottleIsFoundByAnyOfItsNames() {
        #expect(finder.find(KeptQuery(name: "kanamycin")) == .found([.stock(kan)]))
        #expect(finder.find(KeptQuery(name: "my loading dye")) == .found([.stock(dye)]))
        #expect(finder.find(KeptQuery(name: "tetracycline")) == .found([]))
    }

    @Test func aLocationHoldsWhatIsDeeperInside() {
        #expect(finder.find(KeptQuery(location: "freezer two")) == .found([.stock(amp), .stock(kan), .location(box)]))
        #expect(finder.find(KeptQuery(kinds: [.stock], location: "box a")) == .found([.stock(kan)]))
        #expect(finder.find(KeptQuery(location: "shelf 9")) == .noSuchLocation("shelf 9"))
    }

    @Test func bottlesWithNoDateAreNotPartOfLastWeek() throws {
        let first = try #require(CalendarDay(year: 2026, month: 12, day: 14))
        let last = try #require(CalendarDay(year: 2026, month: 12, day: 20))
        #expect(finder.find(KeptQuery(made: first...last)) == .found([.stock(kan)]))
    }

    @Test func aSharedNameAsksWhichLocation() throws {
        let other = Location(name: "box a")
        let two = KeptFinder(stocks: [kan], places: LocationList([freezer, box, other]), lexicon: finder.lexicon)
        #expect(two.find(KeptQuery(location: "box A")) == .whichLocation([box, other]))
    }

    /// A close name is fine to show, but must never fill in a concentration.
    @Test func aCloseNameIsNotALookup() {
        #expect(finder.bottles(named: "loading dye") == [dye])
        #expect(StockFinder(stocks: finder.stocks, lexicon: finder.lexicon).bottles(of: "loading dye") == .none)
    }

    @Test func aSearchFindsKitsAndRecipesByWhatIsInThem() throws {
        let kit = ReagentKit(name: "Miniprep", setup: [.init(text: "Ethanol added", day: try WeekFixtures.day(2026, 12, 3))])
        let recipe = Recipe(
            name: "Lysis mix", volume: Volume(50, .milliliters),
            parts: [.init(name: "Kan", amount: .volume(Volume(1, .milliliters)))])
        var all = finder
        (all.kits, all.recipes) = ([kit], [recipe])
        #expect(all.search("mini") == [.kit(kit)])
        #expect(all.search("ethanol") == [.kit(kit)])
        #expect(all.search("lysis") == [.recipe(recipe)])
        #expect(all.search("kan") == [.stock(kan), .recipe(recipe)])
        // Asking by voice where something is stays about bottles and locations.
        #expect(all.find(KeptQuery(name: "mini")) == .found([]))
    }

    @Test func aSearchFindsProtocolsRunsPlatesAndMeetings() throws {
        let saved = SavedProtocol(bench: try ProtocolFixtures.saved(["Spin", "Elute"]))
        var item = FollowedRun(run: try ProtocolRun(of: saved.bench, at: ProtocolFixtures.start))
        try item.run.next(at: ProtocolFixtures.at(5))
        try item.run.note("Tube cracked", at: ProtocolFixtures.at(9))
        try item.run.skip(reason: "no buffer", at: ProtocolFixtures.at(10))
        let untouched = FollowedRun(run: try ProtocolRun(of: saved.bench, at: ProtocolFixtures.start))
        var plate = PlateMap(shape: GridShape(rows: 2, columns: 2))
        plate.addSamples("Knockout 3")
        var meeting = LabMeeting(day: try WeekFixtures.day(2026, 12, 3))
        meeting.add(.init(.saw, "The gel smeared"))
        var all = finder
        (all.protocols, all.runs, all.plates, all.meetings) = ([saved], [untouched, item], [plate], [meeting])
        #expect(all.search("elute") == [.savedProtocol(saved), .run(item)])
        #expect(all.search("cracked") == [.run(item)])
        #expect(all.search("no buffer") == [.run(item)])
        #expect(all.search("knock") == [.plate(plate)])
        #expect(all.search("smeared") == [.meeting(meeting)])
        // Its session already tells about it.
        var session = Session(startedAt: ProtocolFixtures.start)
        try session.add(LogEntry(.step(StepEvent(run: item.id, protocolName: "Example", step: item.run.steps[0])), at: session.startedAt))
        all.sessions = [session]
        #expect(all.search("spin") == [.savedProtocol(saved), .session(session)])
        #expect(all.search("cracked") == [.run(item)])
        #expect(all.find(KeptQuery(name: "elute")) == .found([]))
    }

    @Test func everyKindHasATitle() {
        for kind in KeptThing.Kind.allCases { #expect(Copy.lookup("notebook.found.\(kind.rawValue)") != nil, "\(kind)") }
    }

    @Test func oneSearchLooksThroughEverything() throws {
        let topic = Topic(name: "Kinase work")
        var session = Session(startedAt: Date(timeIntervalSinceReferenceDate: 0))
        session.rename("Café day")
        session.file(in: topic.id, isChosen: true)
        try session.add(LogEntry(.reading(LoggedValue("annealing temperature", .count(58))), at: session.startedAt))
        let note = LogEntry(.note(Note("Kan plates look odd")), at: session.startedAt)
        try session.add(note)
        var all = finder
        (all.sessions, all.notes, all.topics) = ([session], [note], TopicList([topic]))
        #expect(all.search("kan") == [.note(note), .stock(kan)])
        #expect(all.search("KIN") == [.topic(topic), .session(session), .note(note)])
        #expect(all.search("cafe anneal") == [.session(session)])
        #expect(all.search("box") == [.location(box)])
        #expect(all.search("load") == [.stock(dye)])
        // In the middle of a word is not a match.
        #expect(all.search("nase").isEmpty)
        #expect(all.search(" - ").isEmpty)
        // Only bottles and locations are ever in a location.
        #expect(all.find(KeptQuery(location: "box a")) == .found([.stock(kan)]))
        let day = CalendarDay(session.startedAt)
        #expect(all.find(KeptQuery(made: day...day)) == .found([.session(session), .note(note)]))
    }
}
