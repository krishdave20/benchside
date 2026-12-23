import Foundation
import Testing

@testable import Benchside

struct ExpiryTests {
    private let us = Locale(identifier: "en_US")
    private let today: CalendarDay

    init() throws { today = try WeekFixtures.day(2026, 12, 23) }

    private func bottle(_ expires: CalendarDay? = nil) throws -> Stock {
        Stock(name: "Kan", concentration: try LabelConcentration(50, .milligramsPerMilliliter), expires: expires)
    }

    // MARK: Files

    @Test func bottlesAndKitsSavedBeforeHaveNoDate() throws {
        let old = #"{"id":"6F1B7B2C-0B52-4A53-9C39-0F4B1D7C2A11","name":"Kan","concentration":{"number":50,"unit":"mg/mL"}}"#
        #expect(try JSONDecoder().decode(Stock.self, from: Data(old.utf8)).expires == nil)
        let kit = #"{"id":"6F1B7B2C-0B52-4A53-9C39-0F4B1D7C2A11","name":"Miniprep","setup":[]}"#
        #expect(try JSONDecoder().decode(ReagentKit.self, from: Data(kit.utf8)).expires == nil)
    }

    @Test func theDateIsSavedAndReadAgain() throws {
        let bottle = try bottle(today)
        #expect(try JSONDecoder().decode(Stock.self, from: JSONEncoder().encode(bottle)) == bottle)
        let kit = ReagentKit(name: "Miniprep", expires: today)
        #expect(try JSONDecoder().decode(ReagentKit.self, from: JSONEncoder().encode(kit)) == kit)
    }

    // MARK: Forms

    @Test func aNewBottleOrKitHasNoDateUntilOneIsPicked() throws {
        #expect(StockDraft(name: "Kan", number: "50").expires == nil && KitDraft().expires == nil)
    }

    @Test func changingSomethingElseKeepsTheDate() throws {
        let saved = try bottle(today)
        var draft = StockDraft(saved, locale: us)
        draft.note = "door"
        #expect(try draft.stock(among: [saved], locale: us).expires == today)
        draft.expires = nil
        #expect(try draft.stock(among: [saved], locale: us).expires == nil)
        var kit = KitDraft(ReagentKit(name: "Miniprep", expires: today))
        kit.name = "Midiprep"
        #expect(try kit.kit().expires == today)
        #expect(ReagentKit(name: "Miniprep", expires: today).adding("Ethanol added", on: today).expires == today)
    }

    /// A bottle that is past its date can still be written down.
    @Test func aDateInThePastIsAllowed() throws {
        var draft = StockDraft(name: "Kan", number: "50", made: nil)
        draft.expires = today.adding(-400)
        #expect(try draft.stock(among: [], locale: us, today: today).expires == today.adding(-400))
    }

    @Test func theDateTellsTwoBottlesApart() throws {
        let (one, other) = (try bottle(today), try bottle(today.adding(1)))
        #expect(!one.looksLike(other))
        #expect(StockText().label(one) != StockText().label(other))
    }

    // MARK: The calendar

    @Test func aDateIsNearFromThirtyDaysBefore() throws {
        #expect(ExpiryDate(today.adding(31), today: today) == .later)
        #expect(ExpiryDate(today.adding(30), today: today) == .near(days: 30))
        #expect(ExpiryDate(today, today: today) == .near(days: 0))
        #expect(ExpiryDate(today.adding(-1), today: today) == .passed)
        // Over a leap day.
        let (before, after) = (try WeekFixtures.day(2028, 2, 28), try WeekFixtures.day(2028, 3, 1))
        #expect(before.days(until: after) == 2)
    }

    /// Only what the calendar says. The app cannot know what is in the bottle.
    @Test func theWordsAreAboutTheDateOnly() throws {
        let text = StockText()
        #expect(text.nearExpiry(nil, today: today) == nil && text.nearExpiry(today.adding(31), today: today) == nil)
        #expect(try #require(text.nearExpiry(today.adding(5), today: today)).contains("5 days"))
        for days in [-40, -1, 0, 1, 5, 30] {
            let words = try #require(text.nearExpiry(today.adding(days), today: today))
            #expect(words.contains(text.day(today.adding(days))), "\(words)")
            for claim in ["good", "bad", "safe", "still", "expired", "throw", "old", "use"] {
                #expect(!words.lowercased().split(separator: " ").contains(Substring(claim)), "\(words)")
            }
        }
    }
}
