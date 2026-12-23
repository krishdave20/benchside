import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct PlateSheetTests {
    @Test func theScreenItWasLeftOnIsKept() throws {
        let file = try ItemFile.plates.container(inMemory: true)
        let keeper = ItemKeeper(store: ItemStore<PlateSheet>(container: file))
        var sheet = PlateSheet(shape: PlateFormat.wells96.shape)
        sheet.stage = .filling
        sheet.map.toggle(Well(row: 0, column: 0))
        keeper.put(sheet)
        let again = ItemKeeper(store: ItemStore<PlateSheet>(container: file))
        #expect(again.items == [sheet])
        #expect(again.items.first?.map.next?.name == "A2")
    }

    /// The next reagent into the same plate is a second entry, and the first is written only once.
    @Test func eachPassIsOneEntry() throws {
        let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { TimerFixtures.start })
        log.start()
        var sheet = PlateSheet(shape: GridShape(rows: 1, columns: 2))
        for _ in 0..<2 {
            for well in sheet.map.plan { sheet.map.toggle(well) }
            let answer = try #require(sheet.map.record.map { LoggedCalculation($0) })
            sheet.kept.finish(answer, in: log)
            sheet.kept.finish(answer, in: log)
            sheet.startAgain()
        }
        #expect(log.current?.entries.count == 2)
        #expect(sheet.map.filled.isEmpty)
    }

    @Test func platesAreNamedByTheirWells() {
        for format in PlateFormat.allCases { #expect(PlateFormat(format.shape) == format) }
        #expect(PlateFormat(GridShape(rows: 6, columns: 4)) == nil)
        #expect(PlateText().size(PlateFormat.wells384.shape) == "384 wells")
        #expect(PlateText().size(GridShape(rows: 5, columns: 5)) == "5 × 5")
    }

    @Test func aBrushPaintsAWholeRowOrColumn() {
        let (shape, well) = (GridShape(rows: 2, columns: 3), Well(row: 1, column: 2))
        #expect(PlateBrush.row.wells(at: well, on: shape).map(\.name) == ["B1", "B2", "B3"])
        #expect(PlateBrush.column.wells(at: well, on: shape).map(\.name) == ["A3", "B3"])
        #expect(PlateBrush.well.wells(at: well, on: shape) == [well])
    }

    @Test func everyProblemHasWords() {
        let text = PlateText()
        #expect(text.problem(.alreadyFilled([Well(row: 0, column: 0)])).contains("A1"))
        #expect(text.problem(.doesNotFit(needed: 9, free: 6)).contains("9"))
        for key in PlateBrush.allCases.map({ "plate.brush.\($0.rawValue)" }) + FillDirection.allCases.map({ "plate.order.\($0.rawValue)" }) {
            #expect(Copy.lookup(key) != nil, "\(key)")
        }
    }
}
