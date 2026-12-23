import Foundation

/// A kit somebody opened, and what was done to it, such as "Ethanol added" and the day. The words
/// are the person's own. The app knows nothing about any kit.
struct ReagentKit: Identifiable, Codable, Hashable, Sendable, Stored {
    struct Setup: Identifiable, Codable, Hashable, Sendable {
        var id = UUID()
        var text: String
        var day: CalendarDay
    }

    var id = UUID()
    var name: String
    /// Oldest first.
    var setup: [Setup] = []
    /// The expiry date on the box, if the person typed it in. Kits saved before have none.
    var expires: CalendarDay?
    // Kits saved before these two existed have neither.
    /// What is in the box, one thing each, in the person's own words.
    var contents: [String]?
    var note: String?
    // Kits saved before these two existed have neither. They work as they do for a bottle.
    var location: UUID? {
        didSet { if location != oldValue { spot = nil } }
    }
    var spot: Well?

    func adding(_ text: String, on day: CalendarDay) -> ReagentKit {
        var kit = self
        kit.setup = (setup + [Setup(text: text, day: day)]).inOrder
        return kit
    }

    /// "Miniprep" and "miniprep kit" are the same kit to a person.
    func isCalled(_ words: String) -> Bool { Self.plain(name) == Self.plain(words) }

    private static func plain(_ name: String) -> String {
        let words = name.lowercased().split { $0.isWhitespace }
        return (words.count > 1 && words.last == "kit" ? words.dropLast() : words[...]).joined()
    }
}

extension [ReagentKit.Setup] {
    /// By day. Two on the same day stay as they were written.
    var inOrder: [ReagentKit.Setup] {
        enumerated().sorted { ($0.element.day, $0.offset) < ($1.element.day, $1.offset) }.map(\.element)
    }
}
