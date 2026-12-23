import Foundation
import Testing

@testable import Benchside

struct BottleLabelTests {
    private let us = Locale(identifier: "en_US")
    private let today = CalendarDay(Date(timeIntervalSince1970: 1_798_000_000), in: .gmt)

    private func stock(_ name: String, _ number: Double = 50, made: CalendarDay? = nil, initials: String? = nil) throws -> Stock {
        Stock(name: name, concentration: try LabelConcentration(number, .milligramsPerMilliliter), made: made, initials: initials)
    }

    // MARK: Bottles saved by the first version

    @Test func aBottleSavedBeforeStillOpens() throws {
        let old = #"{"id":"6F1B7B2C-0B52-4A53-9C39-0F4B1D7C2A11","name":"Kan","concentration":{"number":50,"unit":"mg/mL"},"note":"freezer door"}"#
        let bottle = try JSONDecoder().decode(Stock.self, from: Data(old.utf8))
        #expect(bottle.name == "Kan")
        #expect(bottle.note == "freezer door")
        #expect(bottle.location == nil && bottle.made == nil && bottle.initials == nil)
        #expect(StockText().made(bottle) == nil)
        // Changing something else must not put a date on it.
        var draft = StockDraft(bottle, locale: us)
        draft.name = "Kanamycin"
        let changed = try draft.stock(among: [bottle], locale: us)
        #expect(changed.made == nil && changed.initials == nil && changed.note == "freezer door")
    }

    @Test func aNewBottleComesBackAsItWasSaved() throws {
        let bottle = Stock(
            name: "Kan", concentration: try LabelConcentration(50, .milligramsPerMilliliter), location: UUID(), made: today,
            initials: "AT")
        #expect(try JSONDecoder().decode(Stock.self, from: JSONEncoder().encode(bottle)) == bottle)
    }

    // MARK: The day

    @Test func aDayIsTheSameInEveryTimeZone() throws {
        let day = try #require(CalendarDay(year: 2026, month: 12, day: 21))
        for hours in [-12, 0, 14] {
            let zone = try #require(TimeZone(secondsFromGMT: hours * 3600))
            #expect(CalendarDay(day.date(in: zone), in: zone) == day)
        }
    }

    @Test func daysThatNeverWereAreRefused() {
        #expect(CalendarDay(year: 2026, month: 2, day: 30) == nil)
        #expect(CalendarDay(year: 2028, month: 2, day: 29) != nil)
        #expect(throws: (any Error).self) {
            try JSONDecoder().decode(CalendarDay.self, from: Data(#"{"year":2026,"month":13,"day":1}"#.utf8))
        }
    }

    @Test func aNewBottleStartsWithTodayAndCannotBeFromTomorrow() throws {
        var draft = StockDraft(name: "Kan", number: "50", initials: "AT")
        #expect(draft.made == .today)
        #expect(try draft.stock(among: [], locale: us).initials == "AT")
        draft.made = CalendarDay(today.date(in: .gmt).addingTimeInterval(86_400), in: .gmt)
        #expect(throws: StockDraft.Problem.madeInTheFuture) { try draft.stock(among: [], locale: us, today: today) }
    }

    /// Made today in Tokyo, and changed later the same day in Chicago.
    @Test func aSavedDayIsAllowedAfterAFlight() throws {
        let tomorrow = CalendarDay(today.date(in: .gmt).addingTimeInterval(86_400), in: .gmt)
        let draft = StockDraft(try stock("Kan", made: tomorrow), locale: us)
        #expect(try draft.stock(among: [], locale: us, today: today).made == tomorrow)
    }

    // MARK: Order and twins

    @Test func newestFirstPutsBottlesWithNoDateLast() throws {
        let earlier = CalendarDay(today.date(in: .gmt).addingTimeInterval(-864_000), in: .gmt)
        let (undated, old, new) = (try stock("amp"), try stock("kan", made: earlier), try stock("tet", made: today))
        #expect([undated, old, new].onShelf(by: .newest) == [new, old, undated])
        #expect([new, old, undated].onShelf(by: .name) == [undated, old, new])
        let fresh = try stock("Kan", made: today)
        #expect([old, fresh].onShelf == [fresh, old])
    }

    @Test func aDateOrALocationTellsTwoBottlesApart() throws {
        let kan = try stock("kan", made: today, initials: "AT")
        #expect(kan.looksLike(try stock("Kan", made: today, initials: "at")))
        #expect(!kan.looksLike(try stock("Kan", made: today, initials: "BT")))
        #expect(!kan.looksLike(try stock("Kan", initials: "AT")))
        var moved = kan
        moved.location = UUID()
        #expect(!kan.looksLike(moved))
    }
}
