import Foundation
import Observation

/// Holds a list of items for the screens and saves each change at once, so nothing is lost if
/// the phone locks or the app is closed.
@MainActor @Observable final class ItemKeeper<Item: Codable & Identifiable & Sendable> where Item.ID == UUID {
    enum Notice: Hashable {
        /// The last change is on screen but not in the file.
        case notSaved
        case unreadable(Int)
    }

    private(set) var items: [Item] = []
    private(set) var notice: Notice?

    /// Nil if the file could not be opened. The app still works, but forgets at the end.
    private let store: (any ItemStoring<Item>)?
    /// Changes that did not reach the file. Each later change tries them again.
    @ObservationIgnored private var unsaved: Set<UUID> = []

    init(store: (any ItemStoring<Item>)?) {
        self.store = store
        do {
            guard let saved = try store?.load() else { notice = .notSaved; return }
            items = saved.items
            if saved.unreadable > 0 { notice = .unreadable(saved.unreadable) }
        } catch {
            notice = .notSaved
        }
    }

    subscript(id: UUID) -> Item? { items.first { $0.id == id } }

    /// Adds the item, or replaces the one with its id.
    func put(_ item: Item) {
        if let index = items.firstIndex(where: { $0.id == item.id }) { items[index] = item } else { items.append(item) }
        write(item.id)
    }

    func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
        write(id)
    }

    /// False if one of them is still in the file.
    func removeAll() -> Bool {
        for item in items { remove(item.id) }
        return notice != .notSaved
    }

    private func write(_ id: UUID) {
        unsaved.insert(id)
        for id in unsaved where (try? write(self[id], id)) != nil { unsaved.remove(id) }
        if !unsaved.isEmpty { notice = .notSaved } else if notice == .notSaved { notice = nil }
    }

    private func write(_ item: Item?, _ id: UUID) throws {
        guard let store else { throw CocoaError(.fileWriteUnknown) }
        if let item { try store.save(item) } else { try store.delete(id) }
    }
}
