import SwiftUI

/// Under something that was just made: a quiet way to save it as a bottle, with the label filled in.
struct SaveAsBottle: View {
    let draft: StockDraft
    @State private var editing: StockDraft?
    @State private var isSaved = false

    var body: some View {
        Group {
            if isSaved {
                Label(Copy.text("stock.madeInto.done"), systemImage: "checkmark").foregroundStyle(Look.faintInk).frame(minHeight: 44)
            } else {
                Button { editing = draft } label: {
                    Label(Copy.text("stock.madeInto"), systemImage: "waterbottle")
                        .foregroundStyle(Look.accent)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .font(.system(.subheadline, design: .rounded, weight: .semibold))
        .frame(maxWidth: .infinity, alignment: .center)
        .sheet(item: $editing) { StockEditor(draft: $0, saved: { _ in isSaved = true }) }
        // Other numbers are another tube.
        .onChange(of: draft) { isSaved = false }
    }
}
