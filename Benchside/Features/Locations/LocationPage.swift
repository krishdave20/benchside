import SwiftUI

/// What is in one location.
struct LocationPage: View {
    let id: UUID
    let deleted: (UndoOffer) -> Void
    @Environment(LocationBook.self) private var book
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(LabThings.self) private var lab
    @Environment(ProfileKeeper.self) private var profile
    @Environment(\.dismiss) private var dismiss
    @State private var editing: LocationDraft?
    @State private var asking: LocationDraft?
    @State private var label: StockDraft?
    @State private var kit: KitDraft?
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
        .sheet(item: $kit) { draft in KitEditor(draft: draft, deleted: { offer = $0 }) }
    }

    private func contents(_ location: Location?) -> some View {
        let inner = book.list.locations(in: id)
        let stocks = shelf.items.filter { $0.location == id }.onShelf
        let kits = lab.kits.items.filter { $0.location == id }.byName
        return List {
            // Only when it is inside something. Otherwise it would repeat the title.
            if let parent = book.list.label(book.list[id]?.inside) {
                LabeledContent(Copy.text("place.inside"), value: parent).onSheet()
            }
            // A box nobody has given a size yet.
            if let location, location.kind?.hasSpots == true {
                Button { editing = LocationDraft(location) } label: {
                    Text(Copy.text("place.size.pick")).frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle())
                .onPage()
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
                SheetTitle("place.inner")
                LocationRows(locations: inner) { offer = $0 }
            }
            if !stocks.isEmpty {
                SheetTitle("place.stocks")
                BottleRows(bottles: stocks) { label = StockDraft($0) }
            }
            KitRows(kits: kits) { kit = KitDraft($0) }
            if inner.isEmpty, stocks.isEmpty, kits.isEmpty {
                Text(Copy.text("place.nothing")).foregroundStyle(Look.faintInk).onPage()
            }
            if location != nil {
                Button(action: addBottle) {
                    Label(Copy.text("stock.add"), systemImage: "plus").frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(isProminent: stocks.isEmpty && kits.isEmpty))
                .onPage()
            }
        }
        .placeSheets(title: book.list[id]?.name ?? "")
    }

    /// Starts out in this location, so only the label is left to fill in.
    private func addBottle() {
        var draft = StockDraft(initials: profile.profile.initials)
        draft.place = Place(id)
        label = draft
    }
}

/// Bottles as rows that open.
struct BottleRows: View {
    let bottles: [Stock]
    let open: (Stock) -> Void

    var body: some View {
        ForEach(Array(bottles.enumerated()), id: \.element.id) { index, stock in
            Button { open(stock) } label: { BottleRow(stock: stock, twins: 1) }
                .buttonStyle(.plain)
                .accessibilityHint(Copy.text("stock.edit.hint"))
                .onSheet(row: index, of: bottles.count)
        }
    }
}

/// Kits as rows that open, under their own title. Nothing at all if there are none.
struct KitRows: View {
    let kits: [ReagentKit]
    let open: (ReagentKit) -> Void

    var body: some View {
        if !kits.isEmpty { SheetTitle("kit.title") }
        ForEach(Array(kits.enumerated()), id: \.element.id) { index, kit in
            Button { open(kit) } label: { KitRow(kit: kit) }
                .buttonStyle(.plain)
                .accessibilityHint(Copy.text("kit.edit.hint"))
                .onSheet(row: index, of: kits.count, hasIcon: false)
        }
    }
}

/// Locations as rows that open.
struct LocationRows: View {
    let locations: [Location]
    let deleted: (UndoOffer) -> Void

    var body: some View {
        ForEach(Array(locations.enumerated()), id: \.element.id) { index, location in
            NavigationLink { LocationPage(id: location.id, deleted: deleted) } label: {
                HStack(spacing: 14) {
                    if let kind = location.kind { KindDrawing(kind: kind).frame(width: 40, height: 40) }
                    Text(location.name).font(.system(.title3, design: .rounded, weight: .semibold))
                }
                .frame(minHeight: 52)
            }
            .onSheet(row: index, of: locations.count)
        }
    }
}
