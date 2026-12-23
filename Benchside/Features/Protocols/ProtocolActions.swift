import SwiftUI

/// Everything that can be done with a protocol, in one menu. The same one opens from the list
/// and from the page.
struct ProtocolMenu: View {
    let item: SavedProtocol
    @Binding var request: ProtocolActions.Request?
    /// Opens a page, for the copy that was just made.
    let open: (UUID) -> Void
    @Environment(ItemKeeper<SavedProtocol>.self) private var library

    var body: some View {
        Button { library.toggleFavorite(item.id) } label: {
            Label(
                Copy.text(item.isFavorite ? "protocol.unstar" : "protocol.star"),
                systemImage: item.isFavorite ? "star.slash" : "star")
        }
        PinButton(.savedProtocol(item.id))
        Button { request = .rename } label: { Label(Copy.text("protocol.rename"), systemImage: "pencil") }
        Button {
            let name = ProtocolText().copyName(of: item.content.name)
            if let copy = try? library.duplicate(item.id, name: name) { open(copy) }
        } label: { Label(Copy.text("protocol.duplicate"), systemImage: "plus.square.on.square") }
        ShareProtocolButton(item: item)
        Button(role: .destructive) { request = .delete } label: { Label(Copy.text("protocol.delete"), systemImage: "trash") }
    }
}

/// The questions asked before a rename or a delete. Shared by the list and the page.
struct ProtocolActions: ViewModifier {
    enum Request { case rename, delete }

    let item: SavedProtocol
    @Binding var request: Request?
    var deleted: () -> Void = {}
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @State private var name = ""

    func body(content: Content) -> some View {
        content
            .onChange(of: request) { if request == .rename { name = item.content.name } }
            .alert(Copy.text("protocol.rename.title"), isPresented: isAsking(.rename)) {
                TextField(Copy.text("protocol.name"), text: $name)
                Button(Copy.text("protocol.cancel"), role: .cancel) {}
                // A blank name is refused, and the old one stays.
                Button(Copy.text("protocol.save")) { try? library.edit(item.id) { $0.name = name.trimmed } }
            }
            .alert(Copy.text("protocol.delete.title", item.content.name), isPresented: isAsking(.delete)) {
                Button(Copy.text("protocol.delete.keep"), role: .cancel) {}
                Button(Copy.text("protocol.delete"), role: .destructive) {
                    library.remove(item.id)
                    deleted()
                }
            } message: {
                Text(Copy.text("protocol.delete.body"))
            }
    }

    private func isAsking(_ wanted: Request) -> Binding<Bool> {
        Binding { request == wanted } set: { if !$0, request == wanted { request = nil } }
    }
}
