import Lexicon
import SwiftUI

/// Under the stock concentration in a calculator: the saved bottle in use, or a way to pick one.
/// It never picks by itself, even when there is only one. With no bottles saved it shows nothing,
/// so the calculators stay as they are for someone who never saves one.
struct BottleOffer: View {
    @Binding var form: CalculatorForm
    let lexicon: LabLexicon
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(LocationBook.self) private var book
    @Environment(ProfileKeeper.self) private var profile
    @State private var isPicking = false
    @State private var adding: StockDraft?

    private var text: StockText { StockText(places: book.list) }
    private var usable: [Stock] { form.usable(shelf.items) }

    var body: some View {
        // Not even an empty stack, which would leave a gap in the form.
        // The antibiotic form has its own words for a bottle in another unit.
        if form.bottle != nil || form.calculator == .antibiotic && !shelf.items.isEmpty || !usable.isEmpty { offer }
    }

    private var offer: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let bottle = form.bottle {
                inUse(bottle)
            } else if form.calculator == .antibiotic {
                if let reagent = form.entries.choice { matches(reagent) }
            } else {
                Button { isPicking = true } label: {
                    Label(Copy.text("stock.offer.pick"), systemImage: "hand.point.up.left.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle())
            }
        }
        .sheet(isPresented: $isPicking) { BottlePicker(lexicon: lexicon, stocks: usable) { form.use($0) } }
        .sheet(item: $adding) { draft in StockEditor(draft: draft, saved: { form.use($0) }) }
        .buzzes(.selection, trigger: form.bottle)
    }

    private func inUse(_ bottle: Stock) -> some View {
        HStack(spacing: 12) {
            Labware(kind: .bottle, mood: .happy).frame(width: 44, height: 54)
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.text("stock.inUse")).font(.footnote.weight(.semibold)).foregroundStyle(Look.faintInk)
                Text(bottle.name).font(Look.title(.headline))
                Text(text.detail(bottle)).font(.subheadline)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Copy.text("stock.from", text.label(bottle, spoken: true)))
            Spacer(minLength: 0)
            Button { form.putBottleBack() } label: {
                Image(systemName: "xmark").font(.headline).frame(width: 48, height: 48).contentShape(Rectangle())
            }
            .accessibilityLabel(Copy.text("stock.putBack"))
        }
        .padding(.leading, 10)
        .padding(.vertical, 8)
        .background(Look.highlighter.opacity(0.35), in: SketchBox(corner: 14))
        .transition(.opacity)
    }

    // MARK: Antibiotics

    @ViewBuilder private func matches(_ reagent: String) -> some View {
        switch StockFinder(stocks: shelf.items.onShelf, lexicon: lexicon).bottles(of: reagent) {
        case .none:
            addButton(name: reagent, title: Copy.text("stock.offer.add", reagent))
        case .one(let bottle) where form.canUse(bottle):
            useButton(bottle, title: Copy.text("stock.offer.one", bottle.name))
        case .one(let bottle):
            Text(bottle.concentration == nil ? Copy.text("stock.offer.noStrength", bottle.name) : Copy.text("stock.offer.wrongUnit", text.label(bottle)))
                .font(.callout)
            if bottle.concentration == nil {
                Button { adding = StockDraft(bottle) } label: {
                    Label(Copy.text("recipe.noStrength.add"), systemImage: "pencil").font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                }
                .foregroundStyle(Look.accent)
            }
        case .which(let bottles):
            let usable = bottles.filter(form.canUse)
            if usable.isEmpty {
                Text(Copy.text("stock.offer.wrongUnits", reagent)).font(.callout)
            } else {
                Text(Copy.text("stock.offer.which", reagent)).font(.headline).accessibilityAddTraits(.isHeader)
                ForEach(usable) { useButton($0, title: $0.name) }
            }
        }
    }

    private func useButton(_ bottle: Stock, title: String) -> some View {
        Button { form.use(bottle) } label: {
            HStack(spacing: 12) {
                Labware(kind: .bottle, isStill: true).frame(width: 36, height: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Look.title(.headline))
                    Text(text.detail(bottle)).font(.system(.subheadline, design: .rounded, weight: .semibold))
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 8)
        }
        .buttonStyle(InkButtonStyle())
        .accessibilityLabel("\(title), \(text.detail(bottle, spoken: true))")
    }

    private func addButton(name: String, title: String) -> some View {
        Button { adding = draft(named: name) } label: {
            Label(title, systemImage: "plus").font(.subheadline.weight(.semibold)).frame(minHeight: 44)
        }
        .foregroundStyle(Look.accent)
    }

    /// Starts with whatever is already typed in the calculator.
    private func draft(named name: String) -> StockDraft {
        let line = form.lines.first { $0.field == form.calculator.stockField }
        return StockDraft(
            name: name, number: line.map { form.text($0.field) } ?? "",
            unit: line.flatMap { form.unit($0) }.flatMap { LabelConcentration.Unit(rawValue: $0.symbol) },
            initials: profile.profile.initials)
    }
}

/// The bottles that fit, for the calculators that do not know which reagent is meant.
struct BottlePicker: View {
    let lexicon: LabLexicon
    let stocks: [Stock]
    let picked: (Stock) -> Void
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(stocks.onShelf) { stock in
                        Button {
                            picked(stock)
                            dismiss()
                        } label: {
                            BottleRow(stock: stock, twins: lexicon.twins(of: stock, in: shelf.items)).padding(.vertical, 12)
                        }
                        .buttonStyle(InkButtonStyle())
                    }
                }
                .padding(20)
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("stock.pick.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("stock.cancel")) { dismiss() } }
            }
        }
        .tint(Look.accent)
        .presentationDetents([.medium, .large])
    }
}
