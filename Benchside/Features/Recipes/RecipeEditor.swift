import SwiftUI

/// The form for one recipe.
struct RecipeEditor: View {
    @State var draft: RecipeDraft
    var deleted: (UndoOffer) -> Void = { _ in }

    @Environment(LabThings.self) private var lab
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isTyping: Bool
    @State private var problem: RecipeDraft.Problem?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        field("recipe.name", $draft.name)
                        HStack(alignment: .bottom, spacing: 10) {
                            field("recipe.volume", $draft.volume).keyboardType(.decimalPad)
                            UnitMenu(unit: $draft.volumeUnit, name: Copy.text("recipe.volume"))
                        }
                    }
                    .sketchCard()
                    Text(Copy.text("recipe.parts")).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
                    ForEach($draft.parts) { $part in self.part($part).sketchCard() }
                    Button { draft.parts.append(.init()) } label: {
                        Label(Copy.text("recipe.part.add"), systemImage: "plus").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(InkButtonStyle())
                    if draft.parts.allSatisfy(\.isBlank) { PasteLink(job: ingredients) }
                    if let problem {
                        Label(Copy.text("recipe.problem.\(problem.rawValue)"), systemImage: "exclamationmark.triangle.fill")
                            .font(.headline)
                            .symbolRenderingMode(.multicolor)
                            .sketchCard()
                    }
                    Button(action: save) { Text(Copy.text("recipe.save")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                    if let saved = lab.recipes[draft.id] {
                        Button {
                            deleted(lab.delete(saved))
                            dismiss()
                        } label: {
                            Label(Copy.text("recipe.delete"), systemImage: "trash").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(InkButtonStyle())
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text(draft.isNew ? "recipe.new" : "recipe.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("pipette.cancel")) { dismiss() } }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(Copy.text("calc.done")) { isTyping = false }.fontWeight(.bold)
                }
            }
        }
        .tint(Look.accent)
        .onChange(of: draft) { problem = nil }
        .buzzes(.warning, trigger: problem) { _, new in new != nil }
    }

    /// They go into the form, and are saved with the recipe.
    private var ingredients: PasteJob {
        .parts(.ingredients, names: { draft.parts.map(\.name).filter { !$0.isBlank } }) { parts in
            draft.parts = draft.parts.filter { !$0.isBlank } + parts.compactMap { RecipeDraft.Part(pasted: $0.name, $0.number, $0.unit) }
            return nil
        }
    }

    private func part(_ part: Binding<RecipeDraft.Part>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom) {
                field("recipe.part.name", part.name)
                Button { draft.parts.removeAll { $0.id == part.wrappedValue.id } } label: {
                    Image(systemName: "xmark").font(.subheadline.bold()).frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Copy.text("recipe.part.remove", part.wrappedValue.name))
            }
            HStack(alignment: .bottom, spacing: 10) {
                field("recipe.part.amount", part.number).keyboardType(.decimalPad)
                Menu {
                    ForEach(RecipeDraft.Unit.allCases, id: \.self) { unit in
                        Button(unit.symbol) { part.wrappedValue.unit = unit }.accessibilityLabel(Copy.text("unit.\(unit.symbol).other"))
                    }
                } label: {
                    MenuLabel(text: part.wrappedValue.unit?.symbol ?? Copy.text("recipe.part.unit"))
                }
                .accessibilityLabel(Copy.text("recipe.part.unit"))
                .accessibilityValue(part.wrappedValue.unit.map { Copy.text("unit.\($0.symbol).other") } ?? "")
            }
        }
    }

    private func field(_ key: String, _ typed: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text(key)).font(.headline).accessibilityHidden(true)
            TextField("", text: typed)
                .autocorrectionDisabled()
                .focused($isTyping)
                .inkField()
                .accessibilityLabel(Copy.text(key))
        }
    }

    private func save() {
        do {
            lab.recipes.put(try draft.recipe(among: lab.recipes.items))
            dismiss()
        } catch {
            problem = error as? RecipeDraft.Problem
            if let problem { AccessibilityNotification.Announcement(Copy.text("recipe.problem.\(problem.rawValue)")).post() }
        }
    }
}
