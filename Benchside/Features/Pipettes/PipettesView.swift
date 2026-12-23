import SwiftUI

/// The pipettes and tubes somebody works with. A tap on one opens it for changes, and a swipe deletes it.
struct PipettesView: View {
    @Environment(ItemKeeper<Pipette>.self) private var rack
    @Environment(ItemKeeper<Tube>.self) private var tubes
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editing: PipetteDraft?
    @State private var editingTube: TubeDraft?
    @State private var offer: UndoOffer?

    var body: some View {
        List {
            if let notice = rack.notice { KitNotice(notice: notice) }
            if rack.items.isEmpty { empty } else { pipettes }
            Button { editing = PipetteDraft() } label: {
                Label(Copy.text("pipette.add"), systemImage: "plus").frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
            .onPage()
            TubeRows(editing: $editingTube, offer: $offer)
        }
        .inkList()
        .navigationTitle(Copy.text("pipette.title"))
        .animation(reduceMotion ? nil : .snappy, value: rack.items)
        .animation(reduceMotion ? nil : .snappy, value: tubes.items)
        .offersUndo($offer)
        .sheet(item: $editing) { draft in PipetteEditor(draft: draft, deleted: { offer = $0 }) }
        .sheet(item: $editingTube) { draft in TubeEditor(draft: draft, deleted: { offer = $0 }) }
    }

    private var empty: some View {
        VStack(spacing: 14) {
            PipetteDrawing(color: nil).frame(height: 150)
            Text(Copy.text("pipette.empty.title")).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
            Text(Copy.text("pipette.empty.body")).foregroundStyle(Look.faintInk)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .onPage()
    }

    private var pipettes: some View {
        let sorted = rack.items.inOrder
        return ForEach(Array(sorted.enumerated()), id: \.element.id) { index, pipette in
            Button { editing = PipetteDraft(pipette) } label: { PipetteRow(pipette: pipette) }
                .buttonStyle(.plain)
                .accessibilityHint(Copy.text("pipette.edit.hint"))
                .swipeActions {
                    Button(role: .destructive) { offer = rack.delete(pipette) } label: {
                        Label(Copy.text("pipette.delete"), systemImage: "trash")
                    }
                }
                .onSheet(row: index, of: sorted.count)
        }
    }
}

extension ItemKeeper<Pipette> {
    /// Deletes a pipette, and says how to get it back.
    func delete(_ pipette: Pipette) -> UndoOffer {
        remove(pipette.id)
        return UndoOffer(words: Copy.text("pipette.deleted", PipetteText().label(pipette))) { [self] in put(pipette) }
    }
}

/// The last change is not in the file, or something in it could not be read.
struct KitNotice<Item: Codable & Identifiable & Sendable>: View where Item.ID == UUID {
    let notice: ItemKeeper<Item>.Notice

    var body: some View {
        Label(words, systemImage: "exclamationmark.triangle.fill").symbolRenderingMode(.multicolor).font(.callout).onPage()
    }

    private var words: String {
        switch notice {
        case .notSaved: Copy.text("pipette.notice.notSaved")
        case .unreadable(let count): Copy.text("pipette.notice.unreadable", String(count))
        }
    }
}

private struct PipetteRow: View {
    let pipette: Pipette
    @ScaledMetric(relativeTo: .headline) private var height = 56
    private let text = PipetteText()

    var body: some View {
        HStack(spacing: 14) {
            PipetteDrawing(color: pipette.color).frame(height: height)
            VStack(alignment: .leading, spacing: 2) {
                if let name = pipette.name { Text(name).font(Look.title(.headline)) }
                Text(text.range(pipette)).font(Look.number(.title3)).monospacedDigit()
                if let color = pipette.color { Text(text.color(color)).font(.subheadline).foregroundStyle(Look.faintInk) }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.full(pipette, spoken: true))
    }
}
