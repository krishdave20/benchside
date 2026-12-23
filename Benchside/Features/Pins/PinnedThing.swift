import SwiftUI

/// A pin with the name of its thing, as it is called now.
struct PinnedThing: Identifiable {
    let pin: Pin
    let name: String
    let symbol: String
    var id: Pin { pin }
}

/// Finds the things behind the pins. A pin whose thing was deleted finds nothing.
@MainActor struct PinFinder {
    let library: ItemKeeper<SavedProtocol>
    let shelf: ItemKeeper<Stock>
    let log: SessionLog

    func list(_ saved: String) -> PinList { PinList(saved).only { thing($0) != nil } }
    func things(_ saved: String) -> [PinnedThing] { PinList(saved).pins.compactMap(thing) }

    func thing(_ pin: Pin) -> PinnedThing? {
        switch pin {
        case .savedProtocol(let id):
            library[id].map { PinnedThing(pin: pin, name: $0.content.name, symbol: "list.clipboard") }
        case .calculator(let calculator):
            PinnedThing(pin: pin, name: Copy.text("calc.name.\(calculator.rawValue)"), symbol: calculator.symbol)
        case .bottle(let id):
            shelf[id].map { PinnedThing(pin: pin, name: $0.name, symbol: "waterbottle") }
        case .note(let id):
            log.entry(id)?.note.map { PinnedThing(pin: pin, name: Self.short($0.text), symbol: "note.text") }
        }
    }

    /// The first line of a note, cut at a word.
    nonisolated static func short(_ text: String, to most: Int = 32) -> String {
        let line = String(text.trimmed.prefix { !$0.isNewline })
        guard line.count > most else { return line }
        let cut = line.prefix(most)
        return (cut.lastIndex(of: " ").map { cut[..<$0] } ?? cut) + "\u{2026}"
    }
}

/// Pin or unpin, for the menu of a protocol, a calculator, a bottle or a note.
struct PinButton: View {
    let pin: Pin
    @AppStorage(PinList.key) private var saved = ""
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(SessionLog.self) private var log

    init(_ pin: Pin) { self.pin = pin }

    var body: some View {
        let list = PinFinder(library: library, shelf: shelf, log: log).list(saved)
        if list.hasRoom(for: pin) {
            Button { saved = list.toggling(pin).text } label: {
                Label(
                    Copy.text(list.contains(pin) ? "pin.remove" : "pin.add"),
                    systemImage: list.contains(pin) ? "pin.slash" : "pin")
            }
        } else {
            // Says why, instead of leaving the line out.
            Button {} label: { Label(Copy.text("pin.full", String(PinList.most)), systemImage: "pin") }.disabled(true)
        }
    }
}
