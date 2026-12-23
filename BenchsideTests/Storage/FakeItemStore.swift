import Foundation

@testable import Benchside

@MainActor final class FakeItemStore<Item: Codable & Identifiable & Sendable>: ItemStoring where Item.ID == UUID {
    struct Broken: Error {}
    var saved: [Item] = []
    var unreadable = 0
    var isBroken = false

    func load() throws -> SavedItems<Item> {
        if isBroken { throw Broken() }
        return SavedItems(items: saved, unreadable: unreadable)
    }

    func save(_ item: Item) throws {
        if isBroken { throw Broken() }
        saved.removeAll { $0.id == item.id }
        saved.append(item)
    }

    func delete(_ id: UUID) throws {
        if isBroken { throw Broken() }
        saved.removeAll { $0.id == id }
    }
}
