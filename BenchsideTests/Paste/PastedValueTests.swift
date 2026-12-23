import Foundation
import Testing

@testable import Benchside

struct PastedValueTests {
    private let us = Locale(identifier: "en_US")
    private let german = Locale(identifier: "de_DE")
    private let units = PastedAmount.Units(allowed: PasteKind.stocks.units)

    // MARK: Amounts

    @Test(arguments: [
        ("50 mg/mL", 50, "mg/mL"), ("50mg/ml", 50, "mg/mL"), ("5 ug/uL", 5, "µg/µL"), ("5 \u{03BC}g/\u{03BC}L", 5, "µg/µL"),
        ("100X", 100, "X"), ("10 x", 10, "X"), ("0.5 M", 0.5, "M"), ("20 units/mL", 20, "U/mL"), ("5 u/ul", 5, "U/µL"),
        ("10% (w/v)", 10, "% w/v"), ("70 % v/v", 70, "% v/v"), ("2.5 uM", 2.5, "µM"),
    ] as [(String, Double, String)])
    func readsAnAmount(text: String, number: Double, unit: String) {
        #expect(PastedAmount(text, units: units, locale: us) == .read(number, unit: unit, rest: nil))
    }

    /// The heart of it: whatever could mean two things is asked about.
    @Test(arguments: [
        "1,000 mg/mL", "5-10 mg/mL", "5 - 10 mg/mL", "~50 mg/mL", "~ 50 mg/mL", "<1 mM", "50 mm", "50 MM", "1 x 10^6", "50 mg/mL or 10 mg/mL", "strong",
        "50 mg", "2 x 5 mM 3", "5e", "10 mg/kg", "50 \u{2013} 60 mM", "1/2 M", "50 mg/mL, 2 tubes",
    ])
    func doubtfulAmountsAreUnclear(text: String) {
        #expect(PastedAmount(text, units: units, locale: us) == .unclear(text))
    }

    @Test func aNumberNeedsAUnit() {
        #expect(PastedAmount("50", units: units, locale: us) == .noUnit(50))
        #expect(PastedAmount("10%", units: units, locale: us) == .percent(10))
        #expect(PastedAmount(" ", units: units, locale: us) == .none)
        var told = units
        (told.plain, told.percent) = ("mg/ml", "% v/v")
        #expect(PastedAmount("50", units: told, locale: us) == .read(50, unit: "mg/mL", rest: nil))
        #expect(PastedAmount("10%", units: told, locale: us) == .read(10, unit: "% v/v", rest: nil))
        #expect(PastedAmount("5 mM", units: told, locale: us) == .read(5, unit: "mM", rest: nil), "What the cell says wins.")
        #expect(PastedAmount("50 mg/mL in water", units: units, locale: us) == .read(50, unit: "mg/mL", rest: "in water"))
    }

    @Test func aThousandCanBeOne() {
        #expect(PastedAmount.number("1,000", locale: us) == nil && PastedAmount.number("1.000", locale: german) == nil)
        #expect(PastedAmount.number("1,5", locale: us) == nil && PastedAmount.number("1,5", locale: german) == 1.5)
        #expect(PastedAmount.number("1,000.5", locale: us) == 1000.5 && PastedAmount.number("1.25", locale: us) == 1.25)
    }

    @Test(arguments: [
        ("Example 50 mg/mL", "Example", nil), ("10X Example", "Example", nil), ("Example (50 mg/mL), box 2", "Example", "box 2"),
        ("Example: 5 M, old", "Example", "old"), ("Example 2X mix", "Example mix", nil), ("1 M Example pH 8", "Example pH 8", nil),
    ] as [(String, String, String?)])
    func aNameCanHoldTheStrength(text: String, name: String, note: String?) throws {
        let split = try #require(PastedAmount.split(name: text, units: units, locale: us))
        #expect(split.name == name && split.note == note)
    }

    @Test(arguments: ["DH5a", "Example M2", "Example", "Example 5 mM and 2 mM", "10X", "Example 15 mL", "Example 5-10 mM"])
    func otherNamesStayWhole(text: String) { #expect(PastedAmount.split(name: text, units: units, locale: us) == nil) }

    // MARK: Dates

    @Test(arguments: [
        "2026-04-03", "2026/4/3", "2026.04.03", "3 Apr 2026", "3-Apr-26", "April 3, 2026", "Apr 3 2026", "3rd April 2026", "Apr. 3, 2026",
    ])
    func plainDates(text: String) throws {
        #expect(PastedDay(text) == .day(try #require(CalendarDay(year: 2026, month: 4, day: 3)), hasMore: false))
    }

    @Test func aDateThatCouldBeSeveralIsAQuestion() throws {
        let april = try #require(CalendarDay(year: 2026, month: 4, day: 3))
        let march = try #require(CalendarDay(year: 2026, month: 3, day: 4))
        #expect(PastedDay("03/04/2026") == .unclear([.dayFirst: april, .monthFirst: march]))
        #expect(PastedDay("03/04/2026", order: .dayFirst) == .day(april, hasMore: false))
        #expect(PastedDay("3.4.2026", order: .monthFirst) == .day(march, hasMore: false))
        guard case .unclear(let days) = PastedDay("03/04/26") else { Issue.record("Three days."); return }
        #expect(days.count == 3)
        guard case .unclear = PastedDay("25/04/26") else { Issue.record("2025 or 2026."); return }
        // Only one of the two exists.
        #expect(PastedDay("25/04/2026") == .day(try #require(CalendarDay(year: 2026, month: 4, day: 25)), hasMore: false))
        #expect(PastedDay("04/04/2026") == .day(try #require(CalendarDay(year: 2026, month: 4, day: 4)), hasMore: false))
    }

    @Test(arguments: ["June 2027", "06/2027", "30 February 2026", "2026-02-30", "soon", "13/13/2026", "20260403", "Mayo 3 2026", "today"])
    func otherTextIsNoDate(text: String) { #expect(PastedDay(text) == .text) }

    @Test func aTimeIsKeptForTheNote() throws {
        #expect(PastedDay("April 3, 2026 4:15 PM") == .day(try #require(CalendarDay(year: 2026, month: 4, day: 3)), hasMore: true))
    }
}
