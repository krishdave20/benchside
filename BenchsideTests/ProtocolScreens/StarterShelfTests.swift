import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct StarterShelfTests {
    private typealias F = StarterFixtures

    private let defaults: UserDefaults
    private let store = FakeItemStore<SavedProtocol>()
    private let library: ItemKeeper<SavedProtocol>
    private let tea: Starter
    private let compost: Starter

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "starters.\(UUID().uuidString)"))
        library = ItemKeeper(store: store)
        tea = try F.starter()
        compost = try F.starter("compost", name: "Compost", fields: #"["plantBiology"]"#)
    }

    private func shelf() -> StarterShelf { StarterShelf([compost, tea], defaults: defaults) }

    @Test func onlyThePersonsFieldsAreOffered() {
        let shelf = shelf()
        #expect(shelf.offered(for: [], beside: []).isEmpty)
        #expect(shelf.offered(for: [.chemistry], beside: []).isEmpty)
        #expect(shelf.offered(for: [.teachingLab], beside: []).map(\.id) == ["tea"])
        #expect(shelf.offered(for: [.teachingLab, .plantBiology], beside: []).map(\.id) == ["compost", "tea"])
        #expect(StarterShelf([], defaults: defaults).offered(for: [.teachingLab], beside: []).isEmpty)
    }

    @Test func hidingLastsAndCanBeUndone() {
        shelf().hide(["tea"])
        let again = shelf()
        #expect(again.offered(for: [.teachingLab, .plantBiology], beside: []).map(\.id) == ["compost"])
        #expect(again.hasHidden(for: [.teachingLab]))
        #expect(!again.hasHidden(for: [.plantBiology]))
        // Bringing back one field's starters leaves the others alone.
        again.showAll(for: [.plantBiology])
        #expect(again.hasHidden(for: [.teachingLab]))
        again.showAll(for: [.teachingLab])
        #expect(shelf().offered(for: [.teachingLab], beside: []).map(\.id) == ["tea"])
    }

    @Test func openingMakesOneCopy() throws {
        let shelf = shelf()
        let id = try library.open(tea)
        #expect(try library.open(tea) == id)
        #expect(library.items.count == 1)
        #expect(library[id]?.origin?.source == tea.source)
        #expect(library[id]?.content == tea.content)
        #expect(shelf.offered(for: [.teachingLab], beside: library.items).isEmpty)
        library.remove(id)
        #expect(shelf.offered(for: [.teachingLab], beside: library.items).map(\.id) == ["tea"])
    }

    @Test func aCopyCanBeEditedAndRestored() throws {
        let id = try library.open(tea)
        #expect(library[id]?.differsFromOrigin == false)
        try library.edit(id) { $0.steps.removeLast() }
        #expect(library[id]?.differsFromOrigin == true)
        try library.restore(id)
        #expect(library[id]?.content == tea.content)
        #expect(library[id]?.differsFromOrigin == false)
        // Each change is a new version, and so is putting it back.
        #expect(library[id]?.bench.version == 3)
        #expect(store.saved == library.items)
    }

    @Test func anOrdinaryProtocolHasNothingToRestore() throws {
        let id = try library.add(ProtocolFixtures.content())
        try library.restore(id)
        #expect(library[id]?.bench.version == 1)
        #expect(library[id]?.differsFromOrigin == false)
    }

    /// Protocols saved before there were starters have no origin in their file.
    @Test func olderSavedProtocolsStillRead() throws {
        let old = SavedProtocol(bench: try ProtocolFixtures.saved(), isFavorite: true)
        let data = try JSONEncoder().encode(old)
        #expect(!String(decoding: data, as: UTF8.self).contains("origin"))
        #expect(try JSONDecoder().decode(SavedProtocol.self, from: data) == old)
    }
}
