import SwiftUI

/// Under a material: the saved bottle that is meant, in one quiet line. Shows nothing without one.
struct MaterialBottleLine: View {
    let material: Material
    // Missing in previews.
    @Environment(MaterialDesk.self) private var materials: MaterialDesk?
    @State private var bottle: StockDraft?

    var body: some View {
        if let materials {
            let fits = materials.bottles(for: material)
            Group {
                if fits.count == 1 {
                    let text = MaterialText(materials: materials)
                    Button { bottle = StockDraft(fits[0]) } label: { line(text.line(fits[0])) }
                        .accessibilityLabel(Copy.text("getout.bottleOf", material.name, text.line(fits[0], spoken: true)))
                        .accessibilityHint(Copy.text("stock.edit.hint"))
                } else if !fits.isEmpty {
                    let count = MaterialText(materials: materials).count(fits.count)
                    Menu { choices(fits, materials) } label: { line(count) }
                        .accessibilityLabel(Copy.text("getout.bottleOf", material.name, count))
                }
            }
            .buttonStyle(.plain)
            .sheet(item: $bottle) { StockEditor(draft: $0) }
        }
    }

    private func choices(_ fits: [Stock], _ materials: MaterialDesk) -> some View {
        let text = StockText(places: materials.book.list)
        return ForEach(fits) { stock in Button(text.label(stock)) { bottle = StockDraft(stock) } }
    }

    private func line(_ words: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "waterbottle").accessibilityHidden(true)
            Text(words).multilineTextAlignment(.leading).monospacedDigit()
            Image(systemName: "chevron.forward").font(.caption.bold()).accessibilityHidden(true)
        }
        .font(.subheadline)
        .foregroundStyle(Look.faintInk)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
        .contentShape(Rectangle())
    }
}

/// At the foot of the materials: the same things, sorted by where they are kept.
struct GetOutButton: View {
    let protocolID: UUID
    @Environment(MaterialDesk.self) private var materials: MaterialDesk?
    @State private var isOpen = false

    var body: some View {
        if materials != nil {
            Button { isOpen = true } label: {
                Label(Copy.text("getout.open"), systemImage: "checklist").frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle())
            .padding(.top, 8)
            .sheet(isPresented: $isOpen) {
                PlanSheet(title: Copy.text("getout.open")) { GetOutRows(source: .saved(protocolID)) }
            }
        }
    }
}

/// In the record of a run, and next to "same as last time".
struct UsedBottles: View {
    let bottles: [UsedBottle]
    var title = "session.bottles"
    private let text = UsedBottleText()

    var body: some View {
        if !bottles.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(Copy.text(title)).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
                ForEach(bottles) { used in
                    Text(text.line(used)).monospacedDigit().accessibilityLabel(text.line(used, spoken: true))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .sketchCard()
        }
    }
}
