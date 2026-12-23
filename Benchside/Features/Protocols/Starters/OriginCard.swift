import SwiftUI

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
