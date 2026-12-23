import Foundation
import Testing

@testable import Benchside

@Suite struct LeavingListTests {
    private func list(_ words: String...) -> LeavingList {
        var list = LeavingList()
        for word in words { list.add(word) }
        return list
    }

    @Test func startsEmpty() { #expect(LeavingList().items.isEmpty) }

    @Test func keepsTheWordsAsWritten() {
        #expect(list("  Kettle OFF ", "Cups in").items.map(\.words) == ["Kettle OFF", "Cups in"])
    }

    @Test func blankWordsAddNothing() {
        var list = LeavingList()
        let id = list.add(" \n")
        #expect(id == nil)
        #expect(list.items.isEmpty)
    }

    @Test func theSameLineIsOnTheListOnce() {
        var list = list("Kettle off")
        let id = list.add("kettle off")
        #expect(id == list.items.first?.id)
        #expect(list.items.count == 1)
    }

    @Test func blankWordsDoNotEraseALine() throws {
        var list = list("Kettle off")
        let id = try #require(list.items.first?.id)
        list.reword(id, " ")
        #expect(list.items.map(\.words) == ["Kettle off"])
        list.reword(id, "Kettle unplugged")
        #expect(list.items.map(\.words) == ["Kettle unplugged"])
    }

    @Test func undoPutsALineBackWhereItWas() throws {
        var list = list("a", "b", "c")
        let before = list
        let taken = list.remove(list.items[1].id)
        let removed = try #require(taken)
        #expect(list.items.map(\.words) == ["a", "c"])
        list.restore(removed.item, at: removed.index)
        #expect(list == before)
        // Asking twice does not double it.
        list.restore(removed.item, at: removed.index)
        #expect(list == before)
    }

    @Test func undoStillWorksOnAShorterList() throws {
        var list = list("a", "b", "c")
        let taken = list.remove(list.items[2].id)
        let removed = try #require(taken)
        list.remove(list.items[1].id)
        list.restore(removed.item, at: removed.index)
        #expect(list.items.map(\.words) == ["a", "c"])
    }

    @Test func movingStopsAtTheEnds() {
        var list = list("a", "b", "c")
        list.shift(list.items[0].id, by: -1)
        #expect(list.items.map(\.words) == ["a", "b", "c"])
        list.shift(list.items[0].id, by: 1)
        #expect(list.items.map(\.words) == ["b", "a", "c"])
        list.shift(list.items[0].id, by: 9)
        #expect(list.items.map(\.words) == ["a", "c", "b"])
    }
}
