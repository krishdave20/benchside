import Foundation
import Testing

@testable import Benchside

struct PinListTests {
    private let some: [Pin] = [.savedProtocol(UUID()), .calculator(.dilution), .bottle(UUID()), .note(UUID())]

    @Test func everyKindReadsBackAsItWasWritten() {
        for pin in some { #expect(Pin(pin.text) == pin) }
        let list = some.prefix(3).reduce(PinList("")) { $0.toggling($1) }
        #expect(list.pins == Array(some.prefix(3)), "In the order they were pinned.")
        #expect(PinList(list.text) == list)
    }

    @Test func aFourthPinIsRefusedAndNothingElseChanges() {
        let full = some.prefix(3).reduce(PinList("")) { $0.toggling($1) }
        #expect(!full.hasRoom(for: some[3]))
        #expect(full.toggling(some[3]) == full)
        #expect(full.hasRoom(for: some[0]), "What is pinned can always be unpinned.")
        #expect(full.toggling(some[0]).toggling(some[3]).pins == [some[1], some[2], some[3]])
    }

    @Test(arguments: ["", ",", "bottle", "bottle:", "bottle:kan", "calculator:teleporter", "robot:\(UUID())", ":::"])
    func whatItCannotReadIsNoPin(text: String) {
        #expect(PinList(text).pins.isEmpty)
        #expect(PinList(text + ",calculator:dilution").pins == [.calculator(.dilution)])
    }

    @Test func aPinCountsOnce() {
        #expect(PinList("calculator:dilution,calculator:dilution").pins.count == 1)
    }

    @Test func longNotesAreCutAtAWord() {
        #expect(PinFinder.short("  Kan plates\nare in the cold room") == "Kan plates")
        #expect(PinFinder.short("Ask about the second gel before pouring anything") == "Ask about the second gel before\u{2026}")
        #expect(PinFinder.short(String(repeating: "A", count: 40)) == String(repeating: "A", count: 32) + "\u{2026}")
    }
}

@MainActor struct PinFinderTests {
    private let library = ItemKeeper(store: FakeItemStore<SavedProtocol>())
    private let shelf = ItemKeeper(store: FakeItemStore<Stock>())
    private let log = SessionLog(sessions: FakeItemStore(), notes: FakeItemStore())
    private var finder: PinFinder { PinFinder(library: library, shelf: shelf, log: log) }

    @Test func aDeletedThingTakesItsPinAlong() throws {
        let miniprep = SavedProtocol(bench: try BenchProtocol(ProtocolContent(name: "Miniprep", steps: [ProtocolStep(name: "Spin")])))
        library.put(miniprep)
        let kan = Stock(name: "Kan", concentration: try LabelConcentration(50, .milligramsPerMilliliter))
        shelf.put(kan)
        let note = try #require(log.writeNote("Gel is at the back"))
        let saved = [Pin.savedProtocol(miniprep.id), .bottle(kan.id), .note(note)].map(\.text).joined(separator: ",")
        #expect(finder.things(saved).map(\.name) == ["Miniprep", "Kan", "Gel is at the back"])

        library.remove(miniprep.id)
        shelf.remove(kan.id)
        #expect(finder.things(saved).map(\.name) == ["Gel is at the back"])
        let list = finder.list(saved)
        #expect(list.hasRoom(for: .calculator(.dilution)), "A deleted thing takes up no place.")
        #expect(list.toggling(.calculator(.dilution)).pins == [.note(note), .calculator(.dilution)], "The next change forgets it.")

        log.remove(note)
        #expect(finder.things(saved).isEmpty)
        log.undoRemove()
        #expect(finder.things(saved).map(\.name) == ["Gel is at the back"], "Undo brings the pin back too.")
    }

    @Test func aNoteInASessionCanBePinnedAndNothingElseInIt() throws {
        log.start()
        let note = try #require(log.writeNote("Digest is running"))
        log.end()
        #expect(finder.thing(.note(note))?.name == "Digest is running")
        #expect(finder.thing(.note(UUID())) == nil)
    }

    @Test func aNewNameShowsAtOnce() throws {
        let note = try #require(log.writeNote("Gel 1"))
        log.editNote(note, text: "Gel 2", tags: [])
        #expect(finder.thing(.note(note))?.name == "Gel 2")
    }
}
