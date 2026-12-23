import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct StarterShelfTests {
    private typealias F = StarterFixtures

    private let store = FakeItemStore<SavedProtocol>()
    private let library: ItemKeeper<SavedProtocol>
    private let tea: Starter
    private let compost: Starter

    init() throws {
        library = ItemKeeper(store: store)
        tea = try F.starter()
        compost = try F.starter("compost", name: "Compost", fields: #"["plantBiology"]"#)
    }

    private func shelf() -> StarterShelf { StarterShelf([compost, tea]) }

    @Test func thePersonsFieldsComeFirst() {
        #expect(shelf().fields(first: []) == [.plantBiology, .teachingLab])
        #expect(shelf().fields(first: [.teachingLab, .chemistry]) == [.teachingLab, .plantBiology])
        #expect(StarterShelf([]).fields(first: [.chemistry]).isEmpty)
        #expect(shelf().starters(in: .teachingLab).map(\.id) == ["tea"])
    }

    @Test func openingMakesOneCopy() throws {
        let id = try library.open(tea)
        #expect(try library.open(tea) == id)
        #expect(library.items.count == 1)
        #expect(library[id]?.origin?.source == tea.source)
        #expect(library[id]?.content == tea.content)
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
