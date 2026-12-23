import Lexicon
import SwiftUI

/// The shelf of saved bottles. A tap on one opens it for changes, and a swipe deletes it.
struct StocksView: View {
    let lexicon: LabLexicon
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(ProfileKeeper.self) private var profile
    @Environment(LocationBook.self) private var book
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("stock.order") private var order = ShelfOrder.name
    @State private var editing: StockDraft?
    /// The bottle somebody is looking for.
    @State private var looking: Stock?
    @State private var offer: UndoOffer?
    @State private var showsLocations = false
    @State private var page: ShelfPage?
    @State private var line = Int.random(in: 1...5)

    var body: some View {
        List {
            if let notice = shelf.notice {
                Text(StockText().notice(notice)).font(.callout).listRowBackground(Look.card)
            }
            if shelf.items.isEmpty { empty } else { bottles }
            Button { editing = StockDraft(initials: profile.profile.initials) } label: {
                Label(Copy.text("stock.add"), systemImage: "plus").frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets())
        }
        .scrollContentBackground(.hidden)
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("tool.stocks"))
        .animation(reduceMotion ? nil : .snappy, value: shelf.items)
        .animation(reduceMotion ? nil : .snappy, value: order)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { more } }
        .navigationDestination(isPresented: $showsLocations) { LocationsView() }
        .shelfPages($page, lexicon: lexicon)
        .offersUndo($offer)
        .sheet(item: $editing) { draft in StockEditor(draft: draft, deleted: { offer = $0 }) }
        .sheet(item: $looking) { WhereIsIt(name: $0.name, place: $0.place) }
    }

    private var more: some View {
        Menu {
            Picker(Copy.text("stock.order"), selection: $order) {
                ForEach(ShelfOrder.allCases, id: \.self) { Text(Copy.text("stock.order.\($0.rawValue)")).tag($0) }
            }
            Button(Copy.text("place.title"), systemImage: "mappin.and.ellipse") { showsLocations = true }
            ShelfPageButtons(page: $page)
        } label: {
            Image(systemName: "ellipsis.circle").frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel(Copy.text("stock.page.more"))
    }

    private var empty: some View {
        VStack(spacing: 14) {
            Labware(kind: .bottle).frame(height: 170)
            Text(Copy.text("stock.empty.title")).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
            Text(Copy.text("stock.empty.body")).foregroundStyle(Look.faintInk)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private var bottles: some View {
        Section {
            ForEach(shelf.items.onShelf(by: order)) { stock in
                Button { editing = StockDraft(stock) } label: {
                    BottleRow(stock: stock, twins: lexicon.twins(of: stock, in: shelf.items)).padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                .accessibilityHint(Copy.text("stock.edit.hint"))
                // The same line is in the menu on the bottle's own page.
                .contextMenu { PinButton(.bottle(stock.id)) }
                .swipeActions {
                    Button(role: .destructive) { offer = shelf.delete(stock) } label: {
                        Label(Copy.text("stock.delete"), systemImage: "trash")
                    }
                }
                .swipeActions(edge: .leading) {
                    if book.list.spot(of: stock.place) != nil {
                        Button { looking = stock } label: { Label(Copy.text("place.where"), systemImage: "mappin.and.ellipse") }
                            .tint(Look.accent)
                    }
                }
            }
        } header: {
            Text(Copy.text("stock.shelf.line.\(line)"))
                .font(.subheadline)
                .foregroundStyle(Look.faintInk)
                .textCase(nil)
        }
        .listRowBackground(Look.card)
    }
}

extension ItemKeeper<Stock> {
    /// Deletes a bottle, and says how to get it back.
    func delete(_ stock: Stock) -> UndoOffer {
        remove(stock.id)
        return UndoOffer(words: Copy.text("stock.deleted", stock.name)) { [self] in
            var back = stock
            // Its spot may have been filled since. It then comes back to the box without one.
            if back.spot != nil, items.contains(where: { $0.place == back.place }) { back.spot = nil }
            put(back)
        }
    }
}

/// One bottle: name, what the label says, where it is, and the note.
struct BottleRow: View {
    let stock: Stock
    /// How many bottles of this reagent there are, this one included.
    let twins: Int
    @Environment(LocationBook.self) private var book

    var body: some View {
        let text = StockText(places: book.list)
        HStack(spacing: 14) {
            Labware(kind: .bottle, isStill: true).frame(width: 46, height: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(stock.name).font(Look.title(.headline))
                Text(text.concentration(stock.concentration)).font(Look.number(.title2)).monospacedDigit()
                if let place = book.list.label(stock.place) {
                    Label(place, systemImage: "mappin.and.ellipse").font(.subheadline)
                }
                if let made = text.made(stock) { Text(made).font(.subheadline).foregroundStyle(Look.faintInk) }
                if let note = stock.note { Text(note).font(.subheadline).foregroundStyle(Look.faintInk) }
                if twins > 1 {
                    Label(Copy.text("stock.twins", String(twins)), systemImage: "square.on.square")
                        .font(.footnote.weight(.semibold))
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.label(stock, spoken: true))
        .accessibilityValue(twins > 1 ? Copy.text("stock.twins", String(twins)) : "")
    }
}
