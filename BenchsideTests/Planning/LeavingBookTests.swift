import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct LeavingBookTests {
    @Test func theListAndTheNoAreKept() throws {
        let name = "leaving.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let book = LeavingBook(defaults: defaults)
        #expect(book.list.items.isEmpty && !book.isDeclined)
        book.change { $0.add("Kettle off") }
        book.decline()

        let later = LeavingBook(defaults: defaults)
        #expect(later.list == book.list)
        #expect(later.isDeclined)
    }
}
