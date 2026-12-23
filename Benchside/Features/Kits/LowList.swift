import Foundation

/// The running low list, and words for it. No views, so tests reach it.
struct LowList {
    let items: [LowItem]

    /// The one already on the list under that name, whatever its capitals.
    func item(_ name: String) -> LowItem? {
        items.first { $0.name.trimmed.localizedCaseInsensitiveCompare(name.trimmed) == .orderedSame }
    }

    /// In the order they were added.
    var names: String { items.map(\.name).joined(separator: ", ") }

    /// To send to whoever orders. One to a line, with its note.
    var note: String { ([Copy.text("low.title")] + items.map { "- \($0.name)" + ($0.note.map { note in " (\(note))" } ?? "") }).joined(separator: "\n") }
}

extension LabThings {
    var lowList: LowList { LowList(items: low.items) }

    /// Puts it on the list. Nil if it is there already or has no name.
    @discardableResult func runningLow(_ name: String, on day: CalendarDay = .today, from bottle: Stock? = nil) -> LowItem? {
        guard let name = name.nilIfBlank, lowList.item(name) == nil else { return nil }
        let item = LowItem(name: name, day: day, bottle: bottle)
        low.put(item)
        return item
    }

    /// The label for the new bottle of something that ran out. Nil if it was never a bottle.
    func nextBottle(for item: LowItem, shelf: ItemKeeper<Stock>, book: LocationBook, initials: String?) -> StockDraft? {
        // The bottle may have moved or been labeled again since.
        item.bottle.map { old in
            let now = shelf[old.id] ?? old
            // The name on the list, unless it is only the label from before somebody renamed the bottle.
            return StockDraft(after: now, called: item.name == old.name ? now.name : item.name, at: book.placeAfter(now.place), initials: initials)
        }
    }
}
