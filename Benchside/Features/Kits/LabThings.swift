import Foundation
import Observation

/// The smaller things kept beside the bottles, together so that a screen can ask for all of them
/// at once. Each still has its own file.
@MainActor @Observable final class LabThings {
    let kits: ItemKeeper<ReagentKit>

    init(kits: (any ItemStoring<ReagentKit>)? = nil) {
        self.kits = ItemKeeper(store: kits)
    }

    convenience init(inMemory: Bool) {
        self.init(kits: Self.open(.kits, inMemory))
    }

    private static func open<Item: Codable & Identifiable & Sendable>(_ file: ItemFile, _ inMemory: Bool) -> ItemStore<Item>?
    where Item.ID == UUID {
        (try? file.container(inMemory: inMemory)).map { ItemStore(container: $0) }
    }

    var count: Int { kits.items.count }

    /// False if something could not be deleted from its file.
    func eraseEverything() -> Bool {
        for kit in kits.items { kits.remove(kit.id) }
        return kits.notice != .notSaved
    }
}
