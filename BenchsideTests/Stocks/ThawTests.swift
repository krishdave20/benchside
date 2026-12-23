import Foundation
import Testing

@testable import Benchside

@MainActor struct ThawTests {
    private let us = Locale(identifier: "en_US")
    private let day: CalendarDay
    private let kan: Stock

    init() throws {
        day = try #require(CalendarDay(year: 2026, month: 12, day: 20))
        kan = Stock(name: "Kan", concentration: try LabelConcentration(50, .milligramsPerMilliliter))
    }

    /// Exactly what version 0.1.10 writes for a bottle in a box.
    @Test func aBottleSavedBeforeThawsStillOpens() throws {
        let old = #"{"id":"6F1B7B2C-0B52-4A53-9C39-0F4B1D7C2A11","name":"Kan","concentration":{"number":50,"unit":"mg/mL"},"spot":{"row":2,"column":3},"location":"6F1B7B2C-0B52-4A53-9C39-0F4B1D7C2A12","made":{"year":2026,"month":12,"day":1},"initials":"AT"}"#
        let bottle = try JSONDecoder().decode(Stock.self, from: Data(old.utf8))
        #expect(bottle.spot?.name == "C4" && bottle.initials == "AT")
        #expect(bottle.thaws == nil && bottle.thawLimit == nil && bottle.thawCount == 0)
        #expect(ThawText().line(bottle) == nil && ThawText().limit(bottle) == nil)
        #expect(!bottle.isAtThawLimit)
    }

    @Test func eachTapCountsAndCanBeTakenBack() throws {
        let later = day.adding(3)
        let bottle = kan.thawed(on: later).thawed(on: day).thawed(on: day)
        #expect(bottle.thawCount == 3 && bottle.lastThaw == later)
        #expect(try JSONDecoder().decode(Stock.self, from: JSONEncoder().encode(bottle)) == bottle)
        #expect(bottle.withoutThaw(on: day).thaws == [day, later])
        #expect(kan.thawed(on: day).withoutThaw(on: day) == kan)
        #expect(kan.withoutThaw(on: day) == kan)
    }

    @Test func onlyThePersonsOwnLimitCounts() {
        var bottle = kan
        for _ in 0..<50 { bottle = bottle.thawed(on: day) }
        #expect(!bottle.isAtThawLimit && ThawText().limit(bottle) == nil)
        bottle.thawLimit = 50
        #expect(bottle.isAtThawLimit && ThawText().limit(bottle)?.contains("50") == true)
        bottle.thawLimit = 0
        #expect(!bottle.isAtThawLimit)
    }

    /// The form does not show thaws, so it must not lose them.
    @Test func changingTheLabelKeepsTheThaws() throws {
        var bottle = kan.thawed(on: day)
        bottle.thawLimit = 5
        var draft = StockDraft(bottle, locale: us)
        // Tapped while the form was open.
        let tapped = bottle.thawed(on: day)
        draft.name = "Kanamycin"
        let changed = try draft.stock(among: [tapped], locale: us)
        #expect(changed.name == "Kanamycin" && changed.thawCount == 2 && changed.thawLimit == 5)
    }

    @Test func aNewBottleStartsWithNoThaws() throws {
        var draft = StockDraft(name: "Amp", number: "100")
        draft.unit = .milligramsPerMilliliter
        #expect(try draft.stock(among: [kan.thawed(on: day)], locale: us).thaws == nil)
    }
}
