import Foundation
import Testing

@testable import Benchside

/// What becomes of the words heard while reading aloud.
@MainActor struct ReadAloudKeptTests {
    @Test func noBackupHasItAndItGoesWithTheAccount() throws {
        let suite = "read.aloud.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        ReadingBook(defaults: defaults).keep(LineReading(line: "Say that again", place: .quiet, heard: [["say that again"]]))
        #expect(defaults.data(forKey: ReadingBook.key) != nil)
        #expect(!SavedSettings.isBackedUp(ReadingBook.key) && SavedSettings.isKnown(ReadingBook.key))
        #expect(SavedSettings.read(from: defaults)[ReadingBook.key] == nil)
        #expect(EraseRule.rule(for: ReadingBook.key) == .always)
        EraseRule.clear([.always], in: defaults)
        #expect(defaults.object(forKey: ReadingBook.key) == nil)
    }
}
