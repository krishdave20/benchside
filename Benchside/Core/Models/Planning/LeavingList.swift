import Foundation

/// What one person checks before they leave the bench. Every line is theirs. The app puts nothing
/// on it, because a list that looked complete could make someone trust it over their own eyes.
///
/// Saved as JSON under these names.
struct LeavingList: Hashable, Codable, Sendable {
    struct Item: Identifiable, Hashable, Codable, Sendable {
        let id: UUID
        fileprivate(set) var words: String
    }

    private(set) var items: [Item] = []

    /// Adds a line at the end and returns it. Asking for one that is there already returns that one.
    /// Nil only if the words are blank.
    @discardableResult mutating func add(_ words: String, id: UUID = UUID()) -> Item.ID? {
        guard let words = words.nilIfBlank else { return nil }
        if let same = items.first(where: { $0.words.lowercased() == words.lowercased() }) { return same.id }
        items.append(Item(id: id, words: words))
        return id
    }

    /// Blank words change nothing. Removing a line is a separate thing to ask for.
    mutating func reword(_ id: Item.ID, _ words: String) {
        guard let words = words.nilIfBlank, let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].words = words
    }

    /// Returns the line and where it was, for Undo.
    @discardableResult mutating func remove(_ id: Item.ID) -> (item: Item, index: Int)? {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return nil }
        return (items.remove(at: index), index)
    }

    /// Puts a removed line back where it was, or as near as the list still allows.
    mutating func restore(_ item: Item, at index: Int) {
        guard !items.contains(where: { $0.id == item.id }) else { return }
        items.insert(item, at: min(max(0, index), items.count))
    }

    /// Moves a line up or down by some places, and stops at the ends.
    mutating func shift(_ id: Item.ID, by places: Int) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let item = items.remove(at: index)
        items.insert(item, at: min(max(0, index + places), items.count))
    }
}
