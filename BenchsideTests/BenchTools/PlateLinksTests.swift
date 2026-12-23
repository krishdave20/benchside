import Foundation
import Testing

@testable import Benchside

/// Samples, plate, mix, fill, result and Notebook, each taking over what the one before it knows.
@MainActor @Suite struct PlateLinksTests {
    private let us = Locale(identifier: "en_US")
    private let start = TimerFixtures.start

    /// Three samples, one of them a control, in triplicate.
    private func plate(copies: Int = 3) throws -> PlateMap {
        var map = PlateMap(shape: GridShape(rows: 3, columns: 4))
        map.name = "Plate 2"
        map.addSamples("WT, KO, no template")
        try map.layOut(copies: copies)
        return map
    }

    private func earlier() -> MixSheet {
        var mix = MixSheet()
        mix.name = "Run 1"
        mix.reagents = [.init(name: "2X mix", volume: "10"), .init(name: "template", volume: "2", isAddedPerTube: true), .init(name: "water", volume: "8"), .init()]
        (mix.reactions, mix.extra, mix.extraKind, mix.isMixing) = ("40", "2", .reactions, true)
        return mix
    }

    private func plan(_ mix: MixSheet) throws -> MixSheet.Plan {
        guard case .done(let plan) = mix.outcome(locale: us) else { throw CancellationError() }
        return plan
    }

    // MARK: Plate to mix

    /// Replicates and controls have wells of their own, so they are in the count already.
    @Test func aReactionForEachPaintedWell() throws {
        let map = try plate()
        #expect(map.reactions == 9)
        let mix = try #require(MixSheet(for: map))
        #expect(mix.reactions == "9" && mix.title == "Plate 2" && mix.plate == map.id)
        #expect(mix.extra.isEmpty && mix.reagents.isEmpty && !mix.isMixing && !mix.isBlank)
    }

    @Test func noNumberWhileItWouldBeAGuess() throws {
        var map = PlateMap(shape: GridShape(rows: 3, columns: 4))
        #expect(map.reactions == nil && MixSheet(for: map) == nil)
        map = try plate()
        map.addSamples("late one")
        #expect(map.reactions == nil && map.unplaced.map(\.name) == ["late one"])
    }

    @Test func anEarlierMixLendsItsReagentsButNotItsNumber() throws {
        var old = earlier()
        old.toggle(try plan(old).rows[0])
        let (map, before) = (try plate(), old.entry(try plan(old)))
        let mix = try #require(MixSheet(for: map, like: old))
        #expect(mix.reagents.map(\.name) == ["2X mix", "template", "water"])
        #expect(mix.reactions == "9" && mix.extra == "2" && mix.extraKind == .reactions)
        #expect(mix.id != old.id && mix.added.isEmpty && !mix.isMixing && !mix.kept.holds(before))
        // 9 reactions and 2 extra, 10 µL each.
        let first = try plan(mix).rows[0].volume
        #expect(close(first, Volume(110, .microliters)))
    }

    @Test func aPlateThatChangedAfterItsMixIsNoticed() throws {
        let (same, smaller) = (try plate(), try plate(copies: 2))
        let mix = try #require(MixSheet(for: same))
        #expect(mix.mismatch(with: same, locale: us) == nil)
        let found = try #require(mix.mismatch(with: smaller, locale: us))
        #expect(found.wells == 6 && found.reactions == 9)
    }

    /// 10 + 8 µL. The template goes in by itself.
    @Test func theWellGetsTheMixWithoutWhatIsAddedByItself() throws {
        let plan = try plan(earlier())
        let volume = try #require(plan.perWell)
        #expect(close(volume, Volume(18, .microliters)))
    }

    // MARK: Many mixes

    @Test func theMixUsedLastIsFirst() throws {
        var (a, b, c) = (earlier(), earlier(), MixSheet())
        b.name = "Run 2"
        #expect([a, b].latestFirst.map(\.id) == [b.id, a.id])
        a.used = start
        #expect([a, b, c].latestFirst.first?.id == a.id)
        // A tick, also by voice, counts as well.
        b.toggle(try plan(b).rows[0], at: start.addingTimeInterval(60))
        #expect([a, b, c].latestFirst.first?.id == b.id)
        let plate = UUID()
        c.plate = plate
        #expect([a, b, c].latest(for: plate)?.id == c.id && [a, b].latest(for: plate) == nil)
        #expect([a, b, c, a].toCopy().map(\.title) == ["Run 2", "Run 1"])
    }

    /// Exactly what a phone has from before mixes had names.
    @Test func aMixFromBeforeNamesStillOpens() throws {
        let old = """
            {"id":"6F0E1C5A-0C4E-4B7D-9A53-0D3B5B0B7C11","reagents":[{"id":"6F0E1C5A-0C4E-4B7D-9A53-0D3B5B0B7C12",\
            "name":"primer","volume":"1.25","isAddedPerTube":false}],"reactions":"10","extra":"10","extraKind":"percent",\
            "isMixing":true,"kept":{},"added":[]}
            """
        let mix = try JSONDecoder().decode(MixSheet.self, from: Data(old.utf8))
        #expect(mix.name == nil && mix.plate == nil && mix.used == nil && mix.isMixing)
        #expect(mix.title == Copy.text("mix.title") && mix.lastUsed == .distantPast)
        let plan = try plan(mix)
        #expect(plan.rows.map(\.name) == ["primer"])
        // Its answer is the same as before, so it is not written into the Notebook a second time.
        #expect(mix.entry(plan) == LoggedCalculation(plan.record))
    }

    @Test func theNameIsOnTheRecordAndInTheHomeLine() throws {
        var mix = earlier()
        let plan = try plan(mix)
        #expect(mix.entry(plan).record.inputs.first == RecordedItem(.label, .text("Run 1")))
        mix.toggle(plan.rows[0], at: start)
        let half = try #require(HalfDone.latest(plates: [], mixes: [mix], now: start, locale: us))
        #expect(half.words().hasPrefix("Run 1"))
    }

    // MARK: Labels

    @Test func labelsBecomeSamples() {
        let caps = ["Prep, day 2 1", "Prep, day 2 2"]
        var sheet = PlateSheet(shape: .rack, name: " Prep, day 2 ", tubes: caps, written: 1)
        #expect(sheet.map.samples.map(\.name) == caps && sheet.map.name == "Prep, day 2")
        #expect(sheet.map.samples.map(sheet.isCapped) == [true, false])
        #expect(sheet.isWaiting(for: caps) && !sheet.isWaiting(for: ["Prep 1"]))
        sheet.map.toggle(Well(row: 0, column: 0))
        #expect(!sheet.isWaiting(for: caps))
    }

    @Test func capsAreTickedInOrderAndARenamedOneOpensAgain() throws {
        var sheet = PlateSheet(shape: .rack)
        let samples = sheet.map.addSamples("A, B, C")
        sheet.tapCap(samples[1])
        #expect(samples.map(sheet.isCapped) == [true, true, false])
        sheet.tapCap(samples[1])
        #expect(samples.map(sheet.isCapped) == [true, false, false])
        sheet.map.rename(samples[0].id, to: "A2")
        let renamed = try #require(sheet.map.samples.first)
        #expect(!sheet.isCapped(renamed))
        let opened = try JSONDecoder().decode(PlateSheet.self, from: JSONEncoder().encode(sheet))
        #expect(opened == sheet)
    }

    // MARK: Notebook

    @Test func aPlanNeverLooksLikeAFilledPlate() throws {
        var map = try plate()
        #expect(PlateMap(shape: .rack).layout == nil)
        let planned = try #require(map.layout)
        #expect(planned.results.prefix(2) == [RecordedItem(.wellsPlanned, .count(9)), RecordedItem(.wellsFilled, .count(0))])
        #expect(planned.results.contains(RecordedItem(.wells, .text("A1 to A3"), name: "WT")))
        for well in map.plan.prefix(4) { map.toggle(well) }
        let half = try #require(map.layout)
        #expect(half.results.prefix(3) == [
            RecordedItem(.wellsFilled, .count(4)), RecordedItem(.filledSoFar, .text("A1 to A4")), RecordedItem(.wellsPlanned, .count(9)),
        ])
        for well in map.plan.dropFirst(4) { map.toggle(well) }
        #expect(map.layout == map.record && map.record != nil)
    }

    /// Kept as a plan and then filled: both are true, so both are there. Neither is there twice.
    @Test func thePlanAndTheFilledPlateAreTwoEntries() throws {
        let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { TimerFixtures.start })
        var sheet = PlateSheet(shape: GridShape(rows: 1, columns: 2))
        sheet.map.addSamples("WT")
        try sheet.map.layOut(copies: 2)
        for _ in 0..<2 { sheet.kept.keep(LoggedCalculation(try #require(sheet.map.layout)), in: log) }
        #expect(log.notes.count == 1)
        for well in sheet.map.plan { _ = sheet.tap(well) }
        for _ in 0..<2 { sheet.kept.keep(LoggedCalculation(try #require(sheet.map.layout)), in: log) }
        #expect(log.notes.count == 2)
    }

    @Test func whatWasSeenNamesThePlate() throws {
        let map = try plate()
        #expect(PlateText().note(" Bands in all but one. ", about: map) == "Plate 2: Bands in all but one.")
        #expect(PlateText().note("Empty", about: PlateMap(shape: PlateFormat.wells96.shape)) == "Plate (96 wells): Empty")
    }

    @Test func theNewLinesHavePlainTwins() {
        for key in ["mix.empty.1", "mix.empty.2"] { #expect(Copy.lookup(key) != nil && Copy.plain(key) != nil, "\(key)") }
        for key in ["mix.reagents", "mix.wells.use", "plate.mix.count"] {
            for end in ["one", "other"] { #expect(Copy.lookup("\(key).\(end)") != nil, "\(key).\(end)") }
        }
    }
}
