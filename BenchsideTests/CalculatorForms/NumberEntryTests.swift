import Foundation
import Testing

@testable import Benchside

struct NumberEntryTests {
    private let us = Locale(identifier: "en_US")
    private let german = Locale(identifier: "de_DE")

    @Test(arguments: [
        ("5", 5), ("0.5", 0.5), (".5", 0.5), ("5.", 5), (" 12 ", 12), ("1,500", 1500), ("12,000,000", 12_000_000),
        ("7e8", 7e8), ("1.5E-3", 1.5e-3), ("0", 0),
    ])
    func reads(text: String, expected: Double) throws {
        #expect(close(try #require(NumberEntry.read(text, locale: us)), expected) || expected == 0)
    }

    @Test(arguments: ["", ".", "1,5", "1,50", ",500", "1.2.3", "-4", "10 mL", "ten", "1e", "e5", "1e99", "nan", "inf", "½"])
    func refuses(text: String) {
        #expect(NumberEntry.read(text, locale: us) == nil)
    }

    @Test func followsThePhone() {
        #expect(NumberEntry.read("1,5", locale: german) == 1.5)
        #expect(NumberEntry.read("1.500", locale: german) == 1500)
        #expect(NumberEntry.read("1.5", locale: german) == nil)
    }

    @Test func countsAreWhole() {
        #expect(NumberEntry.count("212", locale: us) == 212)
        #expect(NumberEntry.count("212.5", locale: us) == nil)
    }
}
