import Foundation
import Testing

@testable import Benchside

/// Only the map itself, so these run without the app.
@Suite struct PlateMapTests {
    private func well(_ row: Int, _ column: Int) -> Well { Well(row: row, column: column) }

    private func map(_ rows: Int = 2, _ columns: Int = 3, samples: String = "") -> PlateMap {
        var map = PlateMap(shape: GridShape(rows: rows, columns: columns))
        map.addSamples(samples)
        return map
    }

    // MARK: Without samples

    @Test func everyWellCountsAndTheOrderIsTheOneChosen() {
        var plate = map()
        #expect(plate.plan.map(\.name) == ["A1", "A2", "A3", "B1", "B2", "B3"])
        plate.direction = .downColumns
        #expect(plate.plan.map(\.name) == ["A1", "B1", "A2", "B2", "A3", "B3"])
        #expect(plate.next == well(0, 0))
    }

    @Test func aWellPassedOverComesUpAgain() {
        var plate = map()
        plate.toggle(well(0, 0))
        plate.toggle(well(0, 2))
        #expect(plate.next == well(0, 1))
        plate.toggle(well(0, 1))
        #expect(plate.next == well(1, 0))
    }

    @Test func undoTakesBackEachTapInTurn() {
        var plate = map()
        plate.toggle(well(0, 0))
        plate.toggle(well(0, 1))
        plate.toggle(well(0, 0))
        #expect(plate.filled == [well(0, 1)])
        #expect(plate.undo() == well(0, 0))
        #expect(plate.filled == [well(0, 0), well(0, 1)])
        #expect(plate.undo() == well(0, 1))
        #expect(plate.undo() == well(0, 0))
        #expect(plate.undo() == nil)
        #expect(plate.filled.isEmpty)
    }

    @Test func thePlaceIsKeptWithItsUndo() throws {
        var plate = map(samples: "WT, KO")
        try plate.layOut(copies: 2)
        plate.toggle(well(0, 0))
        plate.toggle(well(0, 1))
        var read = try JSONDecoder().decode(PlateMap.self, from: JSONEncoder().encode(plate))
        #expect(read == plate)
        #expect(read.next == well(0, 2))
        #expect(read.undo() == well(0, 1))
    }

    // MARK: Painting

    @Test func namesCanBePastedInOneGo() {
        let plate = map(samples: "WT, KO;blank\n  mix 1 \n\n,")
        #expect(plate.samples.map(\.name) == ["WT", "KO", "blank", "mix 1"])
        #expect(plate.number(of: plate.samples[2].id) == 3)
    }

    @Test func onlyPaintedWellsAreFilled() throws {
        var plate = map(samples: "WT")
        try plate.paint([well(0, 1), well(1, 2)], with: plate.samples[0].id)
        #expect(plate.plan == [well(0, 1), well(1, 2)])
        let isMarked = plate.toggle(well(0, 0))
        #expect(!isMarked && plate.filled.isEmpty)
        #expect(plate.sample(in: well(1, 2))?.name == "WT")
        try plate.paint([well(0, 1), well(1, 2)], with: nil)
        #expect(plate.painted.isEmpty && plate.plan.count == 6)
    }

    @Test func oneSampleAtATime() throws {
        var plate = map(samples: "WT, KO")
        let (wt, ko) = (plate.samples[0].id, plate.samples[1].id)
        try plate.paint([well(0, 0), well(1, 0)], with: ko)
        try plate.paint([well(0, 1), well(1, 1)], with: wt)
        #expect(plate.plan.map(\.name) == ["A1", "A2", "B1", "B2"])
        plate.isBySample = true
        #expect(plate.plan.map(\.name) == ["A2", "B2", "A1", "B1"])
    }

    @Test func layingOutUsesTheNextFreeWells() throws {
        var plate = map(samples: "a, b, c")
        try plate.paint([well(0, 1)], with: plate.samples[1].id)
        try plate.layOut(copies: 2)
        #expect(plate.shape.wells(.acrossRows).map { plate.sample(in: $0)?.name } == ["a", "b", "a", "c", "c", nil])
        #expect(throws: PlateMap.Problem.nothingToPlace) { try plate.layOut(copies: 1) }
    }

    @Test func layingOutIsAllOrNothing() {
        var plate = map(samples: "a, b, c")
        #expect(throws: PlateMap.Problem.doesNotFit(needed: 9, free: 6)) { try plate.layOut(copies: 3) }
        #expect(plate.painted.isEmpty)
    }

    /// What is in a tube cannot be changed by painting over it.
    @Test func aFilledWellCannotBeRepainted() throws {
        var plate = map(samples: "WT, KO")
        let (wt, ko) = (plate.samples[0].id, plate.samples[1].id)
        try plate.paint([well(0, 0), well(0, 1)], with: wt)
        plate.toggle(well(0, 0))
        #expect(throws: PlateMap.Problem.alreadyFilled([well(0, 0)])) { try plate.paint([well(0, 0), well(0, 1)], with: ko) }
        #expect(throws: PlateMap.Problem.alreadyFilled([well(0, 0)])) { try plate.remove(wt) }
        #expect(plate.sample(in: well(0, 1))?.name == "WT")
        // Painting it the same again changes nothing, so that is fine.
        try plate.paint([well(0, 0), well(0, 2)], with: wt)
        #expect(plate.painted.count == 3)
        try plate.remove(ko)
        plate.clearMarks()
        try plate.remove(wt)
        #expect(plate.painted.isEmpty && plate.samples.isEmpty)
    }

    @Test func aSizeThatLosesAWellIsRefused() throws {
        var plate = map(samples: "WT")
        try plate.paint([well(1, 2)], with: plate.samples[0].id)
        #expect(throws: PlateMap.Problem.alreadyFilled([well(1, 2)])) { try plate.resize(to: GridShape(rows: 2, columns: 2)) }
        try plate.resize(to: GridShape(rows: 8, columns: 12))
        #expect(plate.shape.count == 96 && plate.painted.count == 1)
    }

    // MARK: The record

    @Test func theRecordComesWhenEverythingIsIn() throws {
        var plate = map(samples: "WT, KO")
        plate.name = "qPCR"
        try plate.layOut(copies: 3)
        for well in plate.plan.dropLast() { plate.toggle(well) }
        #expect(plate.record == nil)
        plate.toggle(well(1, 2))
        let record = try #require(plate.record)
        #expect(record.results.map(\.value) == [.count(6), .text("A1 to A3"), .text("B1 to B3")])
        #expect(record.results.map(\.name) == [nil, "WT", "KO"])
        #expect(record.inputs.first?.value == .text("qPCR"))
    }

    @Test func wellsAreNamedInTheShortestWay() {
        func text(_ names: [(Int, Int)]) -> String { WellRanges.text(names.map { well($0.0, $0.1) }) }
        #expect(text([(0, 2), (0, 0), (0, 1), (2, 2)]) == "A1 to A3, C3")
        #expect(text([(0, 0), (1, 0), (2, 0), (3, 0)]) == "A1 to D1")
        #expect(text([(0, 0), (0, 1)]) == "A1, A2")
        #expect(text([]) == "")
    }

    @Test func theLargestPlateWorks() {
        var plate = map(16, 24)
        for well in plate.plan { plate.toggle(well) }
        #expect(plate.isDone && plate.filled.count == 384)
    }
}
