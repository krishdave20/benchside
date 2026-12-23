import Foundation
import Lexicon

extension LabThings {
    func check(_ recipe: Recipe, making volume: Volume? = nil, shelf: ItemKeeper<Stock>, lexicon: LabLexicon) -> RecipeCheck {
        RecipeCheck(recipe, making: volume ?? recipe.volume, stocks: shelf.items, isSameName: lexicon.isSameName)
    }
}

extension LabHandler {
    /// Only looks. A recipe is written by hand, because every number in it matters.
    func recipe(_ request: ThingRequest) -> Decision? {
        guard request.action == .find else { return nil }
        let recipes = lab.recipes.items
        guard !recipes.isEmpty else { return refused(Copy.text("recipe.none")) }
        guard let name = request.name?.nilIfBlank else {
            let ready = recipes.filter { lab.check($0, shelf: shelf, lexicon: lexicon).isReady }.map(\.name)
            return answer { _ in
                ready.isEmpty ? Copy.text("recipe.answer.none") : Copy.text("recipe.answer", ready.sorted().joined(separator: ", "))
            }
        }
        guard let recipe = recipes.first(where: { Location.isSameName($0.name, name) }) else {
            return refused(Copy.text("recipe.unknown", name))
        }
        let check = lab.check(recipe, shelf: shelf, lexicon: lexicon)
        return answer { spoken in
            let parts = check.missing.compactMap { line in
                RecipeText().problem(line, spoken: spoken).map { "\(line.part.name): \($0)" }
            }
            return "\(recipe.name). " + (parts.isEmpty ? RecipeText().summary(check) : parts.joined(separator: " "))
        }
    }
}
