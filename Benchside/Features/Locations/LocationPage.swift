import SwiftUI

/// What is in one location.
struct LocationPage: View {
    let id: UUID
    let deleted: (UndoOffer) -> Void
    @Environment(LocationBook.self) private var book
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    @State private var editing: LocationDraft?
    @State private var asking: LocationDraft?
    @State private var label: StockDraft?
    @State private var toDelete: Location?
    @State private var offer: UndoOffer?

    var body: some View {
        let location = book.list[id]
        Group {
            if let location, location.grid != nil {
                BoxPage(location: location, offer: $offer)
                    .background { PageBackground() }
                    .foregroundStyle(Look.ink)
                    .navigationTitle(location.name)
                    .navigationBarTitleDisplayMode(.inline)
            } else {
                contents(location)
            }
        }
        .toolbar {
            if let location = book.list[id] {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button(Copy.text("place.edit"), systemImage: "pencil") { editing = LocationDraft(location) }
                        Button(Copy.text("place.step.new"), systemImage: "plus") { editing = LocationDraft(inside: location.id) }
                        Button(Copy.text("place.delete.plain"), systemImage: "trash", role: .destructive) { toDelete = location }
                    } label: {
                        Image(systemName: "ellipsis.circle").frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel(Copy.text("place.more", location.name))
                }
            }
        }
        // The page is about to close, so the list behind it is the one that offers Undo.
        .deletesLocation($toDelete) {
            deleted($0)
            dismiss()
        }
        .offersUndo($offer)
        .sheet(item: $editing) { LocationEditor(draft: $0) }
        .sheet(item: $asking) { KindQuestion(draft: $0) }
        .sheet(item: $label) { draft in StockEditor(draft: draft, deleted: { offer = $0 }) }
    }

    private func contents(_ location: Location?) -> some View {
        let inner = book.list.locations(in: id)
        let stocks = shelf.items.filter { $0.location == id }.onShelf
        return List {
            // Only when it is inside something. Otherwise it would repeat the title.
            if let parent = book.list.label(book.list[id]?.inside) {
                LabeledContent(Copy.text("place.inside"), value: parent).listRowBackground(Look.card)
            }
            // A box nobody has given a size yet.
            if let location, location.kind?.hasSpots == true {
                Button(Copy.text("place.size.pick")) { editing = LocationDraft(location) }
                    .font(.headline)
                    .frame(minHeight: 52)
                    .listRowBackground(Look.card)
            }
            // Any answer makes this go away, "something else" included.
            if let location, location.asksKind {
                Button { asking = LocationDraft(location) } label: {
                    HStack {
                        Text(Copy.text("place.kind.ask")).foregroundStyle(Look.ink)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.forward").font(.caption.bold()).foregroundStyle(Look.accent)
                    }
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowBackground(Look.card)
            }
            if !inner.isEmpty {
                Section(Copy.text("place.inner")) { LocationRows(locations: inner) { offer = $0 } }
            }
            if !stocks.isEmpty {
                Section(Copy.text("place.stocks")) {
                    ForEach(stocks) { stock in
                        Button { label = StockDraft(stock) } label: { BottleRow(stock: stock, twins: 1) }
                            .buttonStyle(.plain)
                            .accessibilityHint(Copy.text("stock.edit.hint"))
                    }
                }
                .listRowBackground(Look.card)
            }
            if inner.isEmpty, stocks.isEmpty {
                Text(Copy.text("place.nothing")).foregroundStyle(Look.faintInk).listRowBackground(Look.card)
            }
        }
        .placeList(title: book.list[id]?.name ?? "")
    }
}

/// Locations as rows that open.
struct LocationRows: View {
    let locations: [Location]
    let deleted: (UndoOffer) -> Void

    var body: some View {
        ForEach(locations) { location in
            NavigationLink { LocationPage(id: location.id, deleted: deleted) } label: {
                HStack(spacing: 14) {
                    if let kind = location.kind { KindDrawing(kind: kind).frame(width: 40, height: 40) }
                    Text(location.name).font(.system(.title3, design: .rounded, weight: .semibold))
                }
                .frame(minHeight: 52)
            }
        }
        .listRowBackground(Look.card)
    }
}
