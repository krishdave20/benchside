import SwiftUI

/// A box, rack or plate, opened. Tap a cap to open what is in it, tap a ring to put something
/// there, or drag a cap to another spot.
struct BoxPage: View {
    let location: Location
    @Binding var offer: UndoOffer?

    private enum Page: Identifiable {
        case filling(Well)
        case bottle(StockDraft)
        case others

        var id: String {
            switch self {
            case .filling(let well): "fill \(well.name)"
            case .bottle(let draft): "bottle \(draft.id?.uuidString ?? "new")"
            case .others: "others"
            }
        }
    }

    /// A drop on a spot that is in use.
    private struct Swap { let thing: UUID, other: UUID, spot: Well }

    @Environment(LocationBook.self) private var book
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(ProfileKeeper.self) private var profile
    @State private var page: Page?
    @State private var swap: Swap?
    @State private var moves = 0
    private let text = LocationText()

    var body: some View {
        let others = book.loose(in: location.id).count + book.list.locations(in: location.id).count
        VStack(alignment: .leading, spacing: 12) {
            Text(book.list.trail(Place(location.id)))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Look.faintInk)
                .accessibilityLabel(book.list.label(location.id) ?? location.name)
            BoxGrid(location: location, tapped: open, dropped: move)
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
        .sensoryFeedback(.success, trigger: moves)
        .sheet(item: $page) { page in
            switch page {
            case .filling(let well): SpotFiller(location: location, spot: well, isNew: { add(at: well) }, picked: { move($0, to: well) })
            case .bottle(let draft): StockEditor(draft: draft, deleted: { offer = $0 })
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

    private func name(_ thing: UUID) -> String { shelf[thing]?.name ?? "?" }

    private func open(_ well: Well) {
        if let bottle = book.filled(in: location.id)[well].flatMap({ shelf[$0] }) {
            page = .bottle(StockDraft(bottle))
        } else {
            page = .filling(well)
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

/// What to put in an empty spot: a new bottle, or one that is already saved.
private struct SpotFiller: View {
    let location: Location
    let spot: Well
    let isNew: () -> Void
    let picked: (UUID) -> Void
    @Environment(LocationBook.self) private var book
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let loose = Set(book.loose(in: location.id))
        let bottles = shelf.items.onShelf
        NavigationStack {
            List {
                Button(action: isNew) {
                    Label(Copy.text("stock.add"), systemImage: "plus")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .listRowBackground(Look.card)
                // The ones that are in this box already, but nobody has said where.
                section("place.spot.loose", bottles.filter { loose.contains($0.id) })
                section("place.spot.saved", bottles.filter { !loose.contains($0.id) })
            }
            .placeList(title: Copy.text("place.spot.fill", spot.name))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("place.cancel")) { dismiss() } }
            }
        }
        .tint(Look.accent)
    }

    @ViewBuilder private func section(_ title: String, _ bottles: [Stock]) -> some View {
        if !bottles.isEmpty {
            Section(Copy.text(title)) {
                ForEach(bottles) { stock in
                    Button {
                        dismiss()
                        picked(stock.id)
                    } label: { BottleRow(stock: stock, twins: 1) }
                        .buttonStyle(.plain)
                }
            }
            .listRowBackground(Look.card)
        }
    }
}

/// What is in a box without a spot of its own.
private struct OtherThings: View {
    let location: Location
    @Environment(LocationBook.self) private var book
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    @State private var label: StockDraft?
    @State private var offer: UndoOffer?

    var body: some View {
        NavigationStack {
            List {
                LocationRows(locations: book.list.locations(in: location.id)) { offer = $0 }
                ForEach(book.loose(in: location.id).compactMap { shelf[$0] }) { stock in
                    Button { label = StockDraft(stock) } label: { BottleRow(stock: stock, twins: 1) }
                        .buttonStyle(.plain)
                        .accessibilityHint(Copy.text("stock.edit.hint"))
                }
                .listRowBackground(Look.card)
            }
            .placeList(title: location.name)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(Copy.text("place.done")) { dismiss() } }
            }
        }
        .tint(Look.accent)
        .offersUndo($offer)
        .sheet(item: $label) { draft in StockEditor(draft: draft, deleted: { offer = $0 }) }
    }
}

/// "Where is it?": the box, with one spot marked. Only for looking.
struct WhereIsIt: View {
    let name: String
    let place: Place
    @Environment(LocationBook.self) private var book
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text(book.list.trail(place))
                    .font(Look.title(.title2))
                    .accessibilityLabel(book.list.label(place) ?? "")
                if let location = book.list[place.location] { BoxGrid(location: location, mark: place.spot) }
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
