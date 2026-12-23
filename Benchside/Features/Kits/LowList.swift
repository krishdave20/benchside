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
    @discardableResult func runningLow(_ name: String, on day: CalendarDay = .today) -> LowItem? {
        guard let name = name.nilIfBlank, lowList.item(name) == nil else { return nil }
        let item = LowItem(name: name, day: day)
        low.put(item)
        return item
    }
}
