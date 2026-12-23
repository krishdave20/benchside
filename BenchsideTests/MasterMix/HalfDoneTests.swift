import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct HalfDoneTests {
    private let us = Locale(identifier: "en_US")
    private let now = TimerFixtures.start

    private func plate(_ wells: Int, minutesAgo: Double) -> PlateSheet {
        var sheet = PlateSheet(shape: GridShape(rows: 1, columns: 3))
        sheet.stage = .filling
        sheet.map.name = "Plate 2"
        for well in sheet.map.plan.prefix(wells) { _ = sheet.tap(well, at: now.addingTimeInterval(-60 * minutesAgo)) }
        return sheet
    }

    private func mix(_ rows: Int, minutesAgo: Double) throws -> MixSheet {
        var sheet = MixSheet()
        sheet.reagents = [.init(name: "2X mix", volume: "12.5"), .init(name: "primer", volume: "1.25")]
        (sheet.reactions, sheet.extra, sheet.isMixing) = ("10", "0", true)
        guard case .done(let plan) = sheet.outcome(locale: us) else { throw CancellationError() }
        for row in plan.rows.prefix(rows) { sheet.toggle(row, at: now.addingTimeInterval(-60 * minutesAgo)) }
        return sheet
    }

    private func latest(_ plates: [PlateSheet], _ mixes: [MixSheet] = []) -> HalfDone? {
        HalfDone.latest(plates: plates, mixes: mixes, now: now, locale: us)
    }

    /// The line must not show up for somebody who left nothing half done.
    @Test func nothingHalfDoneSaysNothing() throws {
        #expect(latest([], []) == nil)
        #expect(latest([plate(0, minutesAgo: 1), plate(3, minutesAgo: 1)], [try mix(0, minutesAgo: 1), try mix(2, minutesAgo: 1)]) == nil)
        #expect(latest([plate(1, minutesAgo: 25 * 60)]) == nil)
        var changing = try mix(1, minutesAgo: 1)
        changing.isMixing = false
        #expect(latest([], [changing]) == nil)
    }

    @Test func theLastOneTouchedComesUp() throws {
        let (plate, mix) = (plate(1, minutesAgo: 5), try mix(1, minutesAgo: 9))
        let found = try #require(latest([self.plate(2, minutesAgo: 30), plate], [mix]))
        #expect(found == .plate(plate) && found.page == .plate(plate.id))
        #expect(found.words().contains("Plate 2") && found.words().contains("A2"))
        let other = try #require(latest([], [mix]))
        #expect(other.page == .masterMix && other.words().contains("primer, 12.5\u{00A0}µL"))
        #expect(other.words(spoken: true).contains("12.5 microliters"))
    }

    /// Through a real database, the way it is after the app was closed.
    @Test func itIsThereAfterTheAppIsKilled() throws {
        let file = try ItemFile.plates.container(inMemory: true)
        let sheet = plate(1, minutesAgo: 5)
        ItemKeeper(store: ItemStore<PlateSheet>(container: file)).put(sheet)
        let opened = ItemKeeper(store: ItemStore<PlateSheet>(container: file)).items
        #expect(latest(opened) == .plate(sheet))
    }
}
