import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Materials, bottles, the low list and the record of a run, together.
@MainActor @Suite struct MaterialDeskTests {
    private typealias F = ProtocolFixtures
    private final class FakeTimers: TimerStarting {
        func start(name: String?, program: TimerProgram) throws -> TimerRun.ID { UUID() }
    }

    private let library = ItemKeeper<SavedProtocol>(store: FakeItemStore<SavedProtocol>())
    private let shelf = ItemKeeper<Stock>(store: FakeItemStore<Stock>())
    private let places = ItemKeeper<Location>(store: FakeItemStore<Location>())
    private let runStore = FakeItemStore<FollowedRun>()
    private let lab = LabThings(inMemory: true)
    private let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { F.start })
    private let desk: ProtocolDesk
    private let materials: MaterialDesk
    private let handler: MaterialHandler
    private let parser: IntentParser
    private let id: UUID

    private let freezer = Location(name: "Freezer 2", kind: .freezer)
    private let fridge = Location(name: "Fridge", kind: .fridge)
    private let boxA: Location
    private let boxB: Location
    private let kan: Stock
    private let buffer: [Stock]

    init() throws {
        let lexicon = try LabLexicon.bundled()
        parser = IntentParser(lexicon: lexicon)
        desk = ProtocolDesk(runs: runStore, library: library, timers: FakeTimers(), log: log, now: { F.start })
        materials = MaterialDesk(
            desk: desk, library: library, shelf: shelf, book: LocationBook(keeper: places, holders: [shelf]), lab: lab, lexicon: lexicon,
            now: { F.start })
        handler = MaterialHandler(materials)
        let grid = GridShape(rows: 9, columns: 9)
        boxA = Location(name: "Box A", inside: freezer.id, kind: .box, grid: grid)
        boxB = Location(name: "Box B", inside: freezer.id, kind: .box, grid: grid)
        for place in [fridge, boxB, boxA, freezer] { places.put(place) }
        kan = Stock(
            name: "kan", concentration: try LabelConcentration(50, .milligramsPerMilliliter), note: "lot 14", location: boxA.id,
            spot: Well(row: 2, column: 3), made: CalendarDay(F.start).adding(-90), expires: CalendarDay(F.start).adding(-2))
        let ten = try LabelConcentration(10, .fold)
        // A closure here could not use `fridge` yet, because the suite is not all set up.
        buffer = [
            Stock(name: "Buffer A", concentration: ten, note: "first", location: fridge.id),
            Stock(name: "Buffer A", concentration: ten, note: "second", location: fridge.id),
        ]
        shelf.put(kan)
        for bottle in buffer { shelf.put(bottle) }
        shelf.put(Stock(name: "IPTG", concentration: try LabelConcentration(100, .millimolar), location: boxB.id, spot: Well(row: 0, column: 0)))
        shelf.put(Stock(name: "SOC", concentration: try LabelConcentration(1, .fold)))
        var content = F.content()
        content.name = "Miniprep"
        content.materials = ["Ice", "IPTG", "Buffer A", "SOC medium", "Kanamycin"].map { Material(name: $0) }
        id = try library.add(content)
    }

    private func material(_ name: String) throws -> Material { try #require(library[id]?.content.materials.first { $0.name == name }) }
    private func row(_ name: String, _ source: MaterialDesk.Source) throws -> GetOutList.Row {
        try #require(materials.list(source).rows.first { $0.material.name == name })
    }
    private func start() throws -> UUID { try desk.start(try #require(library[id])) }
    private func ask(_ said: String) throws -> String {
        guard case .thing(let request) = parser.parse(said).intent, case .ready(let words, _, false)? = handler.plan(request) else { return "" }
        #expect(try handler.carryOut(request).message == words)
        return words.replacing("\u{00A0}", with: " ")
    }

    @Test func theListFollowsThePlaces() {
        let list = materials.list(.saved(id))
        #expect(list.groups.map(\.kind) == [.choose, .place(freezer), .noPlace, .notSaved])
        #expect(list.groups.map { $0.rows.map(\.material.name) } == [["Buffer A"], ["Kanamycin", "IPTG"], ["SOC medium"], ["Ice"]])
    }

    @Test func theLineSaysWhereAndOnlyWhatMatters() throws {
        let text = MaterialText(materials: materials)
        let line = text.line(kan).replacing("\u{00A0}", with: " ")
        #expect(line.hasPrefix("50 mg/mL, C4, Box A, Freezer 2. Expiry date was "))
        #expect(!line.contains("low"))
        lab.runningLow("Kan")
        #expect(text.line(kan).hasSuffix("Running low"))
        #expect(text.warnings(buffer[0]).isEmpty)
        #expect(text.place(kan, inside: freezer) == "C4, Box A")
    }

    @Test func aBottleIsOnlyOnTheRecordOnceItIsTickedOrPicked() throws {
        let run = try start()
        #expect(desk[run]?.bottles == nil)
        materials.toggle(try row("Kanamycin", .run(run)), .run(run))
        materials.pick(buffer[1], for: try material("Buffer A"), .run(run))
        let used = try #require(desk[run]?.bottles)
        #expect(used.map(\.bottle) == [kan.id, buffer[1].id])
        #expect(used[0].note == "lot 14" && used[0].expires == kan.expires && used[0].made == kan.made)
        #expect(desk[run]?.isReady(try material("Kanamycin").id.uuidString) == true)
        materials.toggle(try row("Kanamycin", .run(run)), .run(run))
        #expect(desk[run]?.bottles?.map(\.bottle) == [buffer[1].id])
        // Ticking something that isn't saved puts no bottle anywhere.
        materials.toggle(try row("Ice", .run(run)), .run(run))
        #expect(desk[run]?.bottles?.count == 1)
    }

    @Test func whatWasGotOutBeforeGoesAlong() throws {
        materials.toggle(try row("Kanamycin", .saved(id)), .saved(id))
        materials.pick(buffer[0], for: try material("Buffer A"), .saved(id))
        #expect(materials.list(.saved(id)).groups.first?.kind == .place(freezer) || materials.list(.saved(id)).groups.first?.kind == .place(fridge))
        #expect(runStore.saved.isEmpty)
        let run = try start()
        #expect(desk[run]?.bottles?.map(\.bottle) == [kan.id, buffer[0].id])
        #expect(desk.prepared.isEmpty)
        // The page of the protocol now shows the run.
        #expect(materials.isTicked(try material("Kanamycin"), .saved(id)))
    }

    @Test func theRecordKeepsTheLabelOfThatDay() throws {
        log.start()
        let run = try start()
        materials.toggle(try row("Kanamycin", .run(run)), .run(run))
        try desk.next(run)
        shelf.remove(kan.id)
        materials.pick(buffer[1], for: try material("Buffer A"), .run(run))
        try desk.next(run)
        let session = try #require(log.current)
        #expect(session.runBottles.map(\.name) == ["kan", "Buffer A"])
        #expect(session.bottlesUsed.map(\.name) == ["kan", "Buffer A"])
        for text in [SessionPaper().paper(session).text, MethodsWriter().text(session)] {
            #expect(text.contains("Kanamycin: kan, 50"))
            #expect(text.contains("already past when used, lot 14"))
            #expect(text.contains("Buffer A, 10") && !text.contains("Buffer A: Buffer A"))
        }
        try desk.finish(run)
        #expect(desk.again(run)?.last.bottles?.map(\.name) == ["kan", "Buffer A"])
        #expect(LowAfterRun.names(try #require(desk[run])) == ["kan", "Buffer A"])
        // The next run shows them and uses none by itself.
        let next = try #require(try desk.startAgain(run))
        #expect(desk[next]?.bottles == nil)
        #expect(desk[next]?.last?.bottles?.count == 2)
    }

    @Test func aBottleTakenOffAgainLeavesTheSession() throws {
        log.start()
        let run = try start()
        materials.toggle(try row("Kanamycin", .run(run)), .run(run))
        try desk.next(run)
        materials.toggle(try row("Kanamycin", .run(run)), .run(run))
        try desk.next(run)
        #expect(log.current?.runBottles.isEmpty == true)
    }

    // MARK: By voice

    @Test func saysWhatIsThere() throws {
        let words = try ask("do I have everything for the miniprep")
        #expect(words.hasPrefix("4 of 5 are in My stocks. Not there: Ice. kan: Expiry date was "))
        #expect(try ask("what do I need to get out for the miniprep") ==
            "Which bottle?: Buffer A. Freezer 2: Kanamycin in C4, Box A; IPTG in A1, Box B. No place saved: SOC medium. Not in My stocks: Ice.")
    }

    @Test func thisIsTheRunUnderWay() throws {
        #expect(try ask("where's the kanamycin for this") == "")
        let run = try start()
        #expect(try ask("where's the kanamycin for this").hasPrefix("Kanamycin: 50 mg/mL, C4, Box A, Freezer 2."))
        #expect(try ask("where is the ice for this") == "Ice is not in My stocks.")
        #expect(try ask("where are the plates for this") == "plates is not in the materials of Miniprep.")
        materials.toggle(try row("IPTG", .run(run)), .run(run))
        #expect(try !ask("what do I need to get out").contains("IPTG"))
    }

    @Test(arguments: [
        ("do I have everything for the miniprep", .find, "miniprep", nil), ("do we have everything we need", .find, nil, nil),
        ("do I have everything for this", .find, nil, nil), ("what do I need to get out", .open, nil, nil),
        ("what should I get out for the gel", .open, "gel", nil), ("where's the ethanol for this", .find, nil, "ethanol"),
        ("where's the wash buffer for this protocol", .find, nil, "wash buffer"),
    ] as [(String, ThingRequest.Action, String?, String?)])
    func hears(said: String, action: ThingRequest.Action, name: String?, thing: String?) {
        var request = ThingRequest(action: action, kind: .materials, name: name)
        if let thing { request.details[.text] = .words(thing) }
        #expect(parser.parse(said).intent == .thing(request))
    }

    @Test(arguments: [
        "where's my kan", "where's the ethanol", "do I have any kan", "what's in box A", "where's the buffer for the gel", "get out",
        "do I have everything in box A", "what do I need for 50 mL of LB", "what are we low on", "where was I", "what do I need to do next",
    ])
    func leavesTheRestAlone(said: String) {
        if case .thing(let request) = parser.parse(said).intent { #expect(request.kind != .materials) }
    }
}
