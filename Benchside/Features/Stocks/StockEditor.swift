import SwiftUI

/// The form for one bottle. The label is read back in the drawing's mood, not in words: the
/// bottle looks happy once everything on it makes sense.
struct StockEditor: View {
    @State var draft: StockDraft
    /// Gets the bottle after it is saved, so a calculator can use it straight away.
    var saved: (Stock) -> Void = { _ in }

    private enum Entry { case name, number, note }

    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Entry?
    @State private var problem: StockDraft.Problem?
    @State private var isAskingToDelete = false
    private let text = StockText()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Labware(kind: .bottle, mood: isComplete ? .happy : .calm)
                        .frame(height: 110)
                        .frame(maxWidth: .infinity)
                    fields.sketchCard()
                    if let problem {
                        Label(text.problem(problem), systemImage: "exclamationmark.triangle.fill")
                            .font(.headline)
                            .symbolRenderingMode(.multicolor)
                            .sketchCard()
                    }
                    Button(action: save) { Text(Copy.text("stock.save")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                    if draft.id != nil {
                        Button { isAskingToDelete = true } label: {
                            Label(Copy.text("stock.delete"), systemImage: "trash").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(InkButtonStyle())
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text(draft.id == nil ? "stock.new" : "stock.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.text("stock.cancel")) { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    if focus != .note { Button(Copy.text("calc.next")) { focus = focus == .name ? .number : .note } }
                    Button(Copy.text("calc.done")) { focus = nil }.fontWeight(.bold)
                }
            }
        }
        .tint(Look.accent)
        .onChange(of: draft) { problem = nil }
        .sensoryFeedback(.warning, trigger: problem) { _, new in new != nil }
        .confirmationDialog(
            Copy.text("stock.delete.title", draft.name), isPresented: $isAskingToDelete, titleVisibility: .visible
        ) {
            Button(Copy.text("stock.delete"), role: .destructive) {
                if let id = draft.id { shelf.remove(id) }
                dismiss()
            }
            Button(Copy.text("stock.delete.keep"), role: .cancel) {}
        }
    }

    private var isComplete: Bool { (try? draft.stock(among: shelf.items)) != nil }

    private func save() {
        do {
            let stock = try draft.stock(among: shelf.items)
            shelf.put(stock)
            saved(stock)
            dismiss()
        } catch {
            problem = error as? StockDraft.Problem
            if let problem { AccessibilityNotification.Announcement(text.problem(problem)).post() }
        }
    }

    // MARK: Fields

    private var fields: some View {
        VStack(alignment: .leading, spacing: 16) {
            field("stock.name", hint: "stock.name.hint") {
                TextField("", text: $draft.name)
                    .autocorrectionDisabled()
                    .submitLabel(.next)
                    .onSubmit { focus = .number }
                    .focused($focus, equals: .name)
                    .inkField(isFocused: focus == .name)
                    .accessibilityLabel(Copy.text("stock.name"))
            }
            field("stock.concentration") {
                HStack(spacing: 10) {
                    TextField("", text: $draft.number)
                        .font(Look.number(.title3))
                        .monospacedDigit()
                        .keyboardType(.decimalPad)
                        .focused($focus, equals: .number)
                        .inkField(isFocused: focus == .number)
                        .accessibilityLabel(Copy.text("stock.concentration"))
                    unit
                }
            }
            field("stock.note", hint: "stock.note.hint") {
                TextField("", text: $draft.note)
                    .submitLabel(.done)
                    .focused($focus, equals: .note)
                    .inkField(isFocused: focus == .note)
                    .accessibilityLabel(Copy.text("stock.note"))
            }
        }
    }

    private func field(_ name: String, hint: String? = nil, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text(name)).font(.headline).accessibilityHidden(true)
            content()
            if let hint { Text(Copy.text(hint)).font(.footnote).foregroundStyle(Look.faintInk) }
        }
    }

    private var unit: some View {
        Menu {
            ForEach(LabelConcentration.Unit.allCases, id: \.self) { unit in
                Button(unit.rawValue) { draft.unit = unit }
                    .accessibilityLabel(Copy.text("unit.\(unit.rawValue).other"))
            }
        } label: {
            MenuLabel(text: draft.unit.rawValue)
        }
        .accessibilityLabel(Copy.text("calc.unit", Copy.text("stock.concentration")))
        .accessibilityValue(Copy.text("unit.\(draft.unit.rawValue).other"))
    }
}

/// Lets `.sheet(item:)` open on a draft.
extension StockDraft: Identifiable {}
