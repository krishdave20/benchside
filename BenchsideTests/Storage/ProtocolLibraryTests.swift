import Foundation
import Testing

@testable import Benchside

@MainActor struct ProtocolLibraryTests {
    private let store = FakeItemStore<SavedProtocol>()
    private let library: ItemKeeper<SavedProtocol>

    init() { library = ItemKeeper(store: store) }

    private func copyName(_ count: Int) -> String { count == 1 ? "Example copy" : "Example copy \(count)" }

    @Test func aNewProtocolIsSavedAtOnce() throws {
        let id = try library.add(ProtocolFixtures.content())
        #expect(store.saved.map(\.id) == [id])
        #expect(library[id]?.isFavorite == false)
    }

    @Test func aNameIsNeeded() {
        #expect(throws: ProtocolContent.Problem.noName) { try library.add(ProtocolContent(name: " ")) }
        #expect(store.saved.isEmpty)
    }

    @Test func aRenameIsANewVersion() throws {
        let id = try library.add(ProtocolFixtures.content())
        try library.edit(id) { $0.name = "Other" }
        #expect(store.saved[0].content.name == "Other")
        #expect(store.saved[0].bench.version == 2)
        #expect(throws: ProtocolContent.Problem.noName) { try library.edit(id) { $0.name = "" } }
        #expect(library[id]?.content.name == "Other")
    }

    @Test func aCopyIsSeparateAndHasNoStar() throws {
        let id = try library.add(ProtocolFixtures.content())
        library.toggleFavorite(id)
        #expect(library[id]?.isFavorite == true)
        let first = try #require(try library.duplicate(id, name: copyName))
        let second = try #require(try library.duplicate(id, name: copyName))
        #expect(library[first]?.content.name == "Example copy")
        #expect(library[second]?.content.name == "Example copy 2")
        #expect(library[first]?.isFavorite == false)
        library.remove(id)
        #expect(Set(store.saved.map(\.id)) == [first, second])
    }

    @Test func protocolsComeBackFromTheFile() throws {
        let container = try ItemFile.protocols.container(inMemory: true)
        let library = ItemKeeper(store: ItemStore<SavedProtocol>(container: container))
        let id = try library.add(ProtocolFixtures.content())
        library.toggleFavorite(id)
        let again = ItemKeeper(store: ItemStore<SavedProtocol>(container: container))
        #expect(again.items == library.items)
        #expect(again.notice == nil)
    }
}
