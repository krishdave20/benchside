import Lexicon
import SwiftUI

/// One recipe: what goes in, from which bottle, for the volume being made.
struct RecipePage: View {
    let id: UUID
    let lexicon: LabLexicon
    var deleted: (UndoOffer) -> Void = { _ in }

    @Environment(LabThings.self) private var lab
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(LocationBook.self) private var book
    @Environment(ProfileKeeper.self) private var profile
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isTyping: Bool
    @State private var typed: String
    @State private var unit: Volume.Unit
    @State private var editing: RecipeDraft?
    @State private var bottle: StockDraft?
    /// The entry in the Notebook, once this much has been made.
    @State private var made: LogEntry.ID?
    private let text = RecipeText()

    init(id: UUID, volume: Volume, lexicon: LabLexicon, deleted: @escaping (UndoOffer) -> Void) {
        self.id = id
        self.lexicon = lexicon
        self.deleted = deleted
        let unit: Volume.Unit = volume.value(in: .milliliters) < 1 - 1e-9 ? .microliters : .milliliters
        _unit = State(initialValue: unit)
        _typed = State(initialValue: NumberEntry.text(volume.value(in: unit)))
    }

    /// Nil while the field does not hold a volume. Nothing is then worked out.
    private var volume: Volume? { NumberEntry.read(typed).flatMap { $0 > 0 && $0.isFinite ? Volume($0, unit) : nil } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                making.sketchCard()
                if let recipe = lab.recipes[id], let volume {
                    let check = lab.check(recipe, making: volume, shelf: shelf, lexicon: lexicon)
                    if check.isOverfull {
                        Label(Copy.text("recipe.overfull"), systemImage: "exclamationmark.triangle.fill")
                            .font(.headline)
                            .symbolRenderingMode(.multicolor)
                            .sketchCard()
                    }
                    InkSheet(items: check.lines, hasIcon: false) { line in row(line) }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Copy.text("recipe.fill", text.volume(volume))).font(.headline)
                            .accessibilityLabel(Copy.text("recipe.fill", text.volume(volume, spoken: true)))
                        Text(Copy.text("recipe.formula")).font(.subheadline).monospaced()
                        Text(Copy.text("recipe.left")).font(.subheadline).foregroundStyle(Look.faintInk)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .sketchCard()
                    if !check.lines.isEmpty { MadeIt(recipe: recipe, check: check, volume: volume, made: $made) }
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(lab.recipes[id]?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(Copy.text("recipe.edit")) { editing = lab.recipes[id].map { RecipeDraft($0) } }
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(Copy.text("calc.done")) { isTyping = false }.fontWeight(.bold)
            }
        }
        .sheet(item: $editing) { draft in RecipeEditor(draft: draft, deleted: deleted) }
        .sheet(item: $bottle) { StockEditor(draft: $0) }
        // Another volume, or a changed recipe, is another batch.
        .onChange(of: volume) { made = nil }
        .onChange(of: lab.recipes[id]) { made = nil }
        .buzzes(.success, trigger: made) { $1 != nil }
        // Deleted in the form, so there is nothing left to show.
        .onChange(of: lab.recipes[id] == nil) { _, isGone in if isGone { dismiss() } }
    }

    private var making: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text("recipe.making")).font(.headline).accessibilityHidden(true)
            HStack(spacing: 10) {
                TextField("", text: $typed)
                    .font(Look.number(.title3))
                    .monospacedDigit()
                    .keyboardType(.decimalPad)
                    .focused($isTyping)
                    .inkField(isFocused: isTyping)
                    .accessibilityLabel(Copy.text("recipe.making"))
                UnitMenu(unit: $unit, name: Copy.text("recipe.making"))
            }
        }
    }

    /// The way out of a line that has no bottle yet, or one without a concentration.
    @ViewBuilder private func mend(_ line: RecipeCheck.Line) -> some View {
        switch line.finding {
        case .notSaved: mend("recipe.notSaved.add", "plus") { StockDraft(called: line.part.name, initials: profile.profile.initials) }
        case .noStrength(let stocks) where stocks.count == 1: mend("recipe.noStrength.add", "pencil") { StockDraft(stocks[0]) }
        default: EmptyView()
        }
    }

    private func mend(_ key: String, _ symbol: String, draft: @escaping () -> StockDraft) -> some View {
        Button { bottle = draft() } label: {
            Label(Copy.text(key), systemImage: symbol).font(.subheadline.weight(.semibold)).foregroundStyle(Look.accent)
                .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func row(_ line: RecipeCheck.Line) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(line.part.name).font(Look.title(.headline))
            Text(text.amount(line.amount)).font(Look.number(.title3)).monospacedDigit()
                .accessibilityLabel(text.amount(line.amount, spoken: true))
            if let problem = text.problem(line) {
                Label(problem, systemImage: "exclamationmark.triangle").font(.subheadline.weight(.semibold))
                    .accessibilityLabel(text.problem(line, spoken: true) ?? problem)
                mend(line)
            }
            if case .ready(let uses) = line.finding {
                if uses.count > 1 { Text(Copy.text("recipe.several")).font(.subheadline.weight(.semibold)) }
                ForEach(uses, id: \.stock.id) { use in
                    Label(text.use(use, places: book.list), systemImage: "checkmark").font(.subheadline)
                        .accessibilityLabel(text.use(use, places: book.list, spoken: true))
                    ForEach(use.record?.warnings ?? [], id: \.self) { warning in
                        Text(CalculationText().warning(warning)).font(.footnote.weight(.semibold))
                            .accessibilityLabel(CalculationText().warning(warning, spoken: true))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }
}
