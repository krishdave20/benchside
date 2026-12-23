import Foundation

/// Somewhere things are kept, named by the person. There is one list for the whole app.
struct Location: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    var name: String
    /// The location this one is in, such as a freezer for a box. Nil for one that stands alone.
    var inside: UUID?
    /// When something was last put here, so the picker can show recent ones first.
    var used: Date?

    init(id: UUID = UUID(), name: String, inside: UUID? = nil, used: Date? = nil) {
        self.id = id
        self.name = name
        self.inside = inside
        self.used = used
    }

    /// "Box A", "box a" and "BoxA" are one name.
    static func isSameName(_ a: String, _ b: String) -> Bool { plain(a) == plain(b) }

    private static func plain(_ name: String) -> String { name.filter { !$0.isWhitespace }.lowercased() }
}

/// Anything that can be kept somewhere. It holds the location's id and never a copy of its name,
/// so a new name shows everywhere.
protocol Stored {
    var location: UUID? { get set }
}
