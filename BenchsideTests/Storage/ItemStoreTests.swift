import Foundation
import SwiftData
import Testing

@testable import Benchside

@MainActor struct ItemStoreTests {
    private func stock(_ name: String, _ number: Double = 50) throws -> Stock {
        Stock(name: name, concentration: try LabelConcentration(number, .milligramsPerMilliliter))
    }

    @Test func itemsComeBackInTheOrderTheyWereAdded() throws {
        let container = try ItemFile.stocks.container(inMemory: true)
        let store = ItemStore<Stock>(container: container)
        var (kan, amp) = (try stock("kan"), try stock("amp", 100))
        try store.save(kan)
        try store.save(amp)
        kan.note = "freezer 2"
        try store.save(kan)
        #expect(try ItemStore<Stock>(container: container).load().items == [kan, amp])
        try store.delete(kan.id)
        amp.name = "Amp"
        try store.save(amp)
        #expect(try ItemStore<Stock>(container: container).load().items == [amp])
    }

    @Test func aDamagedRowIsCountedAndLeftAlone() throws {
        let container = try ItemFile.stocks.container(inMemory: true)
        let context = ModelContext(container)
        context.insert(StoredItem(id: UUID(), created: .now, data: Data("{}".utf8)))
        try context.save()
        let store = ItemStore<Stock>(container: container)
        try store.save(try stock("kan"))
        let loaded = try ItemStore<Stock>(container: container).load()
        #expect(loaded.items.map(\.name) == ["kan"])
        #expect(loaded.unreadable == 1)
    }

    // MARK: Keeper

    @Test func everyChangeIsSavedAtOnce() throws {
        let store = FakeItemStore<Stock>()
        let keeper = ItemKeeper(store: store)
        var kan = try stock("kan")
        keeper.put(kan)
        #expect(store.saved == [kan])
        kan.note = "door"
        keeper.put(kan)
        #expect(store.saved == [kan])
        #expect(keeper[kan.id] == kan)
        keeper.remove(kan.id)
        #expect(store.saved.isEmpty)
        #expect(keeper.notice == nil)
    }

    @Test func aFailedChangeIsTriedAgainWithTheNextOne() throws {
        let store = FakeItemStore<Stock>()
        let (kan, amp, tet) = (try stock("kan"), try stock("amp"), try stock("tet"))
        store.saved = [tet]
        let keeper = ItemKeeper(store: store)
        store.isBroken = true
        keeper.put(kan)
        keeper.remove(tet.id)
        #expect(keeper.notice == .notSaved)
        #expect(keeper.items == [kan])
        store.isBroken = false
        keeper.put(amp)
        #expect(keeper.notice == nil)
        #expect(Set(store.saved.map(\.id)) == [kan.id, amp.id])
    }

    @Test func problemsWithTheFileAreSaid() {
        let broken = FakeItemStore<Stock>()
        broken.isBroken = true
        #expect(ItemKeeper(store: broken).notice == .notSaved)
        #expect(ItemKeeper<Stock>(store: nil).notice == .notSaved)
        let damaged = FakeItemStore<Stock>()
        damaged.unreadable = 2
        #expect(ItemKeeper(store: damaged).notice == .unreadable(2))
    }
}
