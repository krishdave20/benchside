import SwiftUI

/// The starters on offer, above the person's own protocols. Nothing at all if there are none.
struct StarterRows: View {
    let starters: [Starter]
    let open: (UUID) -> Void
    @Environment(StarterShelf.self) private var shelf
    @Environment(ItemKeeper<SavedProtocol>.self) private var library

    var body: some View {
        if !starters.isEmpty {
            HStack {
                Text(Copy.text("protocol.starters")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
                Spacer()
                options("protocol.starters.options") {
                    Button(Copy.text("protocol.starters.hideAll"), systemImage: "eye.slash") {
                        shelf.hide(starters.map(\.id))
                    }
                }
            }
            ForEach(starters, content: row)
        }
    }

    private func row(_ starter: Starter) -> some View {
        HStack(spacing: 4) {
            Button { if let copy = try? library.open(starter) { open(copy) } } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(starter.content.name).font(Look.title(.headline))
                    Text(ProtocolText().stepCount(starter.content.steps.count))
                        .font(.subheadline).foregroundStyle(Look.faintInk)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            // Without a style of their own, every button in a list row fires at once.
            .buttonStyle(.plain)
            .accessibilityHint(Copy.text("protocol.starters.open.hint"))
            options("protocol.starters.row.options", starter.content.name) { hide(starter) }
        }
        .sketchCard()
        .swipeActions(edge: .trailing, allowsFullSwipe: false) { hide(starter) }
    }

    private func hide(_ starter: Starter) -> some View {
        Button(Copy.text("protocol.starters.hide"), systemImage: "eye.slash") { shelf.hide([starter.id]) }
    }

    private func options(_ label: String, _ name: String = "", @ViewBuilder content: () -> some View) -> some View {
        Menu(content: content) {
            Image(systemName: "ellipsis").font(.headline).foregroundStyle(Look.accent)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Copy.text(label, name))
    }
}

/// Where a protocol came from, and the way back to how it was.
struct OriginCard: View {
    let item: SavedProtocol
    let origin: SavedProtocol.Origin
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @State private var isAsking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Copy.text("protocol.origin.source", origin.source)).font(.subheadline)
            // Once it is edited, the source no longer vouches for every line.
            if item.differsFromOrigin {
                Text(Copy.text("protocol.origin.changed")).font(.subheadline).foregroundStyle(Look.faintInk)
                Button(Copy.text("protocol.origin.restore")) { isAsking = true }.buttonStyle(InkButtonStyle())
            }
        }
        .sketchCard()
        .alert(Copy.text("protocol.origin.restore.title"), isPresented: $isAsking) {
            Button(Copy.text("protocol.origin.restore.keep"), role: .cancel) {}
            Button(Copy.text("protocol.origin.restore"), role: .destructive) { try? library.restore(item.id) }
        } message: {
            Text(Copy.text("protocol.origin.restore.body"))
        }
    }
}
