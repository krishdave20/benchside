import SwiftUI

/// A box, rack or plate, opened. Tap a cap to open what is in it, tap a ring to put something
/// there, or drag a cap to another spot.
struct BoxPage: View {
    let location: Location
    @Binding var offer: UndoOffer?

    private enum Page: Identifiable {
        case filling(Well)
        case bottle(StockDraft)
        case kit(KitDraft)
        case others

        var id: String {
            switch self {
            case .filling(let well): "fill \(well.name)"
            case .bottle(let draft): "bottle \(draft.id?.uuidString ?? "new")"
            case .kit(let draft): "kit \(draft.id)"
            case .others: "others"
            }
        }
    }

    /// A drop on a spot that is in use.
    private struct Swap { let thing: UUID, other: UUID, spot: Well }

    @Environment(LocationBook.self) private var book
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(LabThings.self) private var lab
    @Environment(ProfileKeeper.self) private var profile
    @State private var page: Page?
    @State private var swap: Swap?
    @State private var moves = 0
    private let text = LocationText()

    var body: some View {
        let others = book.loose(in: location.id).count + book.list.locations(in: location.id).count
        VStack(alignment: .leading, spacing: 12) {
            BoxGrid(location: location, tapped: open, dropped: move) {
                Text(book.list.trail(Place(location.id)))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Look.faintInk)
                    .accessibilityLabel(book.list.label(location.id) ?? location.name)
            }
            if let next = book.nextFree(in: location.id) {
                Button { page = .filling(next) } label: {
                    Text(Copy.text("place.spot.next", next.name)).frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
            } else {
                Text(Copy.text("place.spot.full")).font(.headline)
            }
            if others > 0 {
                Button { page = .others } label: {
                    Text(Copy.text("place.spot.others", String(others))).frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle())
            }
        }
        .padding(16)
        .frame(maxHeight: .infinity, alignment: .top)
        .buzzes(.success, trigger: moves)
        .sheet(item: $page) { page in
            switch page {
            case .filling(let well): SpotFiller(location: location, spot: well, isNew: { add(at: well) }, picked: { move($0, to: well) })
            case .bottle(let draft): StockEditor(draft: draft, deleted: { offer = $0 }, takesLists: true)
            case .kit(let draft): KitEditor(draft: draft, deleted: { offer = $0 })
            case .others: OtherThings(location: location)
            }
        }
        .confirmationDialog(
            swap.map { text.taken($0.spot, by: name($0.other)) } ?? "",
            isPresented: Binding(get: { swap != nil }, set: { if !$0 { swap = nil } }),
            titleVisibility: .visible, presenting: swap
        ) { swap in
            Button(text.trade(swaps: book.hasSpot(swap.thing), other: name(swap.other))) { trade(swap) }
            Button(Copy.text("place.spot.another"), role: .cancel) {}
        }
    }

    private func name(_ thing: UUID) -> String { PlacedThings(shelf: shelf, lab: lab).name(thing) }

    private func open(_ well: Well) {
        switch book.filled(in: location.id)[well].flatMap({ PlacedThings(shelf: shelf, lab: lab)[$0] }) {
        case .bottle(let bottle): page = .bottle(StockDraft(bottle))
        case .kit(let kit): page = .kit(KitDraft(kit))
        case nil: page = .filling(well)
        }
    }

    private func add(at well: Well) {
        var draft = StockDraft(initials: profile.profile.initials)
        draft.place = Place(location.id, well)
        page = .bottle(draft)
    }

    private func move(_ thing: UUID, to well: Well) {
        let place = Place(location.id, well)
        guard book.place(of: thing) != place else { return }
        do {
            let undo = try book.move(thing, to: place)
            done(Copy.text("place.spot.moved", name(thing), well.name), undo)
        } catch LocationBook.SpotProblem.taken(let other) {
            swap = Swap(thing: thing, other: other, spot: well)
        } catch {
            // The spot or the bottle has just been deleted, and the page already shows that.
        }
    }

    private func trade(_ swap: Swap) {
        guard let undo = try? book.trade(swap.thing, to: Place(location.id, swap.spot)) else { return }
        done(Copy.text("place.spot.moved", name(swap.thing), swap.spot.name), undo)
    }

    private func done(_ words: String, _ undo: @escaping @MainActor () -> Void) {
        moves += 1
        offer = UndoOffer(words: words, undo: undo)
    }
}

/// What to put in an empty spot: a new bottle, or a bottle or kit that is already saved.
private struct SpotFiller: View {
    let location: Location
    let spot: Well
    let isNew: () -> Void
    let picked: (UUID) -> Void
    @Environment(LocationBook.self) private var book
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(LabThings.self) private var lab
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let loose = Set(book.loose(in: location.id))
        let bottles = shelf.items.onShelf
        let kits = lab.kits.items.byName
        NavigationStack {
            List {
                Button(action: isNew) {
                    Label(Copy.text("stock.add"), systemImage: "plus").frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
                .onPage()
                // The ones that are in this box already, but nobody has said where.
                section("place.spot.loose", bottles.filter { loose.contains($0.id) }, kits.filter { loose.contains($0.id) })
                section("place.spot.saved", bottles.filter { !loose.contains($0.id) }, [])
                section("kit.title", [], kits.filter { !loose.contains($0.id) })
            }
            .placeSheets(title: Copy.text("place.spot.fill", spot.name))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("place.cancel")) { dismiss() } }
            }
        }
        .tint(Look.accent)
    }

    private func pick(_ thing: UUID) {
        dismiss()
        picked(thing)
    }

    @ViewBuilder private func section(_ title: String, _ bottles: [Stock], _ kits: [ReagentKit]) -> some View {
        if !bottles.isEmpty || !kits.isEmpty {
            SheetTitle(title)
            ForEach(Array(bottles.enumerated()), id: \.element.id) { index, stock in
                Button { pick(stock.id) } label: { BottleRow(stock: stock, twins: 1) }
                    .buttonStyle(.plain)
                    .onSheet(row: index, of: bottles.count + kits.count)
            }
            ForEach(Array(kits.enumerated()), id: \.element.id) { index, kit in
                Button { pick(kit.id) } label: { KitRow(kit: kit) }
                    .buttonStyle(.plain)
                    .onSheet(row: bottles.count + index, of: bottles.count + kits.count, hasIcon: false)
            }
        }
    }
}

/// What is in a box without a spot of its own.
private struct OtherThings: View {
    let location: Location
    @Environment(LocationBook.self) private var book
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(LabThings.self) private var lab
    @Environment(\.dismiss) private var dismiss
    @State private var label: StockDraft?
    @State private var kit: KitDraft?
    @State private var offer: UndoOffer?

    var body: some View {
        NavigationStack {
            List {
                let inner = book.list.locations(in: location.id)
                let loose = book.loose(in: location.id)
                let bottles = loose.compactMap { shelf[$0] }
                let kits = loose.compactMap { lab.kits[$0] }
                if !inner.isEmpty {
                    SheetTitle("place.inner")
                    LocationRows(locations: inner) { offer = $0 }
                }
                if !bottles.isEmpty {
                    SheetTitle("place.stocks")
                    BottleRows(bottles: bottles) { label = StockDraft($0) }
                }
                KitRows(kits: kits) { kit = KitDraft($0) }
            }
            .placeSheets(title: location.name)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(Copy.text("place.done")) { dismiss() } }
            }
        }
        .tint(Look.accent)
        .offersUndo($offer)
        .sheet(item: $label) { draft in StockEditor(draft: draft, deleted: { offer = $0 }) }
        .sheet(item: $kit) { draft in KitEditor(draft: draft, deleted: { offer = $0 }) }
    }
}

/// "Where is it?": the box, with one spot marked. Only for looking.
struct WhereIsIt: View {
    let name: String
    let place: Place
    @Environment(LocationBook.self) private var book
    @Environment(\.dismiss) private var dismiss

    private var trail: some View {
        Text(book.list.trail(place))
            .font(Look.title(.title2))
            .accessibilityLabel(book.list.label(place) ?? "")
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                if let location = book.list[place.location], location.grid != nil {
                    BoxGrid(location: location, mark: place.spot) { trail }
                } else {
                    trail
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(Copy.text("place.done")) { dismiss() } }
            }
        }
        .tint(Look.accent)
    }
}
