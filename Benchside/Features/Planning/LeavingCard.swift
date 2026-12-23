import SwiftUI

/// Shown once a session has ended: the person's own list to tick, or an offer to make one.
///
/// The ticks last as long as the card. They are a help in the moment and not a record that
/// anything was done.
struct LeavingCard: View {
    @Environment(LeavingBook.self) private var book
    @State private var ticked: Set<LeavingList.Item.ID> = []
    @State private var isEditing = false

    var body: some View {
        // A group, so the sheet stays open while its first line turns the offer into a list.
        Group {
            if !book.list.items.isEmpty { list } else if !book.isDeclined { offer }
        }
        .sheet(isPresented: $isEditing) { LeavingEditor() }
    }

    private var title: some View {
        Text(Copy.text("leave.title")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 8) {
            title
            ForEach(book.list.items) { item in
                let isTicked = ticked.contains(item.id)
                Button { if isTicked { ticked.remove(item.id) } else { ticked.insert(item.id) } } label: {
                    HStack(spacing: 14) {
                        Image(systemName: isTicked ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(Look.accent)
                        Text(item.words).font(.title3).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 56)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isTicked ? .isSelected : [])
            }
            Text(Copy.text("leave.yours")).font(.callout).foregroundStyle(Look.faintInk)
            edit("leave.change")
        }
        .sketchCard()
        .sensoryFeedback(.selection, trigger: ticked)
    }

    private var offer: some View {
        VStack(alignment: .leading, spacing: 12) {
            title
            Text(Copy.text("leave.offer")).foregroundStyle(Look.faintInk)
            edit("leave.make")
            Button { book.decline() } label: { Text(Copy.text("leave.no")).frame(maxWidth: .infinity) }
                .buttonStyle(InkButtonStyle())
        }
        .sketchCard()
    }

    private func edit(_ key: String) -> some View {
        Button { isEditing = true } label: { Text(Copy.text(key)).frame(maxWidth: .infinity) }.buttonStyle(InkButtonStyle())
    }
}
