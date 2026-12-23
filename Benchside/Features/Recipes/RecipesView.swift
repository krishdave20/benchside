import Lexicon
import SwiftUI

/// "What can I make?": the person's own recipes, each checked against My stocks.
struct RecipesView: View {
    let lexicon: LabLexicon
    @Environment(LabThings.self) private var lab
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editing: RecipeDraft?
    @State private var reading: Recipe?
    @State private var offer: UndoOffer?

    var body: some View {
        List {
            if let notice = lab.recipes.notice { KitNotice(notice: notice) }
            ListNote(words: Copy.text("recipe.body"), labware: .flask, isEmpty: lab.recipes.items.isEmpty).onPage()
            let recipes = lab.recipes.items.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            ForEach(Array(recipes.enumerated()), id: \.element.id) { index, recipe in
                let check = lab.check(recipe, shelf: shelf, lexicon: lexicon)
                Button { reading = recipe } label: {
                    HStack(spacing: 14) {
                        Image(systemName: check.isReady ? "checkmark.circle.fill" : "circle.dotted").font(.title2).foregroundStyle(Look.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(recipe.name).font(Look.title(.headline))
                            Text(RecipeText().summary(check)).font(.subheadline).foregroundStyle(Look.faintInk)
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .combine)
                }
                .buttonStyle(.plain)
                .swipeActions {
                    Button(role: .destructive) { offer = lab.delete(recipe) } label: {
                        Label(Copy.text("recipe.delete"), systemImage: "trash")
                    }
                    Button { editing = RecipeDraft(recipe) } label: { Label(Copy.text("recipe.edit"), systemImage: "pencil") }
                        .tint(Look.accent)
                }
                .onSheet(row: index, of: recipes.count)
            }
            Button { editing = RecipeDraft() } label: {
                Label(Copy.text("recipe.add"), systemImage: "plus").frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
            .onPage()
        }
        .inkList()
        .navigationTitle(Copy.text("recipe.title"))
        .animation(reduceMotion ? nil : .snappy, value: lab.recipes.items)
        .offersUndo($offer)
        .sheet(item: $editing) { draft in RecipeEditor(draft: draft, deleted: { offer = $0 }) }
        .navigationDestination(item: $reading) { RecipePage(id: $0.id, volume: $0.volume, lexicon: lexicon, deleted: { offer = $0 }) }
    }
}

extension LabThings {
    /// Deletes a recipe, and says how to get it back.
    func delete(_ recipe: Recipe) -> UndoOffer {
        recipes.remove(recipe.id)
        return UndoOffer(words: Copy.text("pipette.deleted", recipe.name)) { [self] in recipes.put(recipe) }
    }
}
