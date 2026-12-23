import Lexicon
import SwiftUI

/// The shelf of saved bottles. A tap on one opens it for changes.
struct StocksView: View {
    let lexicon: LabLexicon
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editing: StockDraft?
    @State private var line = Int.random(in: 1...5)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let notice = shelf.notice { Text(StockText().notice(notice)).font(.callout).sketchCard() }
                if shelf.items.isEmpty { empty } else { bottles }
                Button { editing = StockDraft() } label: {
                    Label(Copy.text("stock.add"), systemImage: "plus").frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
            }
            .padding(20)
        }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("tool.stocks"))
        .animation(reduceMotion ? nil : .bouncy, value: shelf.items)
        .sheet(item: $editing) { StockEditor(draft: $0) }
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
    }

    @ViewBuilder private var bottles: some View {
        Text(Copy.text("stock.shelf.line.\(line)")).foregroundStyle(Look.faintInk)
        ForEach(shelf.items.onShelf) { stock in
            Button { editing = StockDraft(stock) } label: {
                BottleRow(stock: stock, twins: lexicon.twins(of: stock, in: shelf.items))
                    .padding(.vertical, 14)
            }
            .buttonStyle(InkButtonStyle())
            .accessibilityHint(Copy.text("stock.edit.hint"))
            .transition(reduceMotion ? .opacity : .scale(scale: 0.9).combined(with: .opacity))
        }
    }
}

/// One bottle: name, what the label says, and the note.
struct BottleRow: View {
    let stock: Stock
    /// How many bottles of this reagent there are, this one included.
    let twins: Int
    private let text = StockText()

    var body: some View {
        HStack(spacing: 14) {
            Labware(kind: .bottle, isStill: true).frame(width: 46, height: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(stock.name).font(Look.title(.headline))
                Text(text.concentration(stock.concentration)).font(Look.number(.title2)).monospacedDigit()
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
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.label(stock, spoken: true))
        .accessibilityValue(twins > 1 ? Copy.text("stock.twins", String(twins)) : "")
    }
}

extension [Stock] {
    /// By name, so two of the same sit next to each other, and then by strength on the label.
    /// Capitals do not count, or "kan" would come before "Kan" whatever their strengths.
    var onShelf: [Stock] {
        sorted { a, b in
            switch a.name.lowercased().localizedStandardCompare(b.name.lowercased()) {
            case .orderedAscending: true
            case .orderedDescending: false
            case .orderedSame: StockText().detail(a).localizedStandardCompare(StockText().detail(b)) == .orderedAscending
            }
        }
    }
}

extension LabLexicon {
    func twins(of stock: Stock, in stocks: [Stock]) -> Int {
        stocks.filter { isSameName($0.name, stock.name) }.count
    }
}
