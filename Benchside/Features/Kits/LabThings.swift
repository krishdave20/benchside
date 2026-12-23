import Foundation
import Observation

/// The smaller things kept beside the bottles, together so that a screen can ask for all of them
/// at once. Each still has its own file.
@MainActor @Observable final class LabThings {
    let kits: ItemKeeper<ReagentKit>
    let low: ItemKeeper<LowItem>
    let recipes: ItemKeeper<Recipe>

    init(
        kits: (any ItemStoring<ReagentKit>)? = nil, low: (any ItemStoring<LowItem>)? = nil,
        recipes: (any ItemStoring<Recipe>)? = nil
    ) {
        self.kits = ItemKeeper(store: kits)
        self.low = ItemKeeper(store: low)
        self.recipes = ItemKeeper(store: recipes)
    }

    convenience init(inMemory: Bool) {
        self.init(kits: Self.open(.kits, inMemory), low: Self.open(.low, inMemory), recipes: Self.open(.recipes, inMemory))
    }

    private static func open<Item: Codable & Identifiable & Sendable>(_ file: ItemFile, _ inMemory: Bool) -> ItemStore<Item>?
    where Item.ID == UUID {
        (try? file.container(inMemory: inMemory)).map { ItemStore(container: $0) }
    }

    var count: Int { kits.items.count + low.items.count + recipes.items.count }

    /// False if something could not be deleted from its file.
    func eraseEverything() -> Bool {
        for kit in kits.items { kits.remove(kit.id) }
        for item in low.items { low.remove(item.id) }
        for recipe in recipes.items { recipes.remove(recipe.id) }
        return kits.notice != .notSaved && low.notice != .notSaved && recipes.notice != .notSaved
    }
}
