import SwiftUI

/// The way to the tools on the Bench screen. With something pinned, the same button names the pins and
/// opens a menu with them, so pinning never adds one more thing to press.
struct ToolsDoor<Face: View>: View {
    let open: (Pin) -> Void
    let openTools: () -> Void
    /// Draws the button from its title and the names of the pins.
    @ViewBuilder let face: (_ title: String, _ names: String?) -> Face
    @AppStorage(PinList.key) private var saved = ""
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(SessionLog.self) private var log

    var body: some View {
        let things = PinFinder(library: library, shelf: shelf, log: log).things(saved)
        if things.isEmpty {
            Button(action: openTools) { face(Copy.text("home.tools"), nil) }
        } else {
            let names = things.map(\.name).formatted(.list(type: .and, width: .narrow))
            Menu {
                Section {
                    ForEach(things) { thing in
                        Button { open(thing.pin) } label: { Label(thing.name, systemImage: thing.symbol) }
                    }
                }
                Button(action: openTools) { Label(Copy.text("pin.allTools"), systemImage: "flask") }
            } label: {
                face(Copy.text("pin.door"), names)
            }
            .menuStyle(.button)
            // Top to bottom as pinned, wherever the menu opens.
            .menuOrder(.fixed)
            .accessibilityLabel(Copy.text("pin.door"))
            .accessibilityValue(names)
        }
    }
}
