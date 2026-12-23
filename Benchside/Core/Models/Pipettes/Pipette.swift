import Foundation

/// One of the person's own pipettes, with the range printed on it.
struct Pipette: Identifiable, Hashable, Codable, Sendable {
    /// Saved by name. The screen decides how each one looks on paper and on the chalkboard.
    enum Color: String, Codable, Sendable, CaseIterable {
        case red, orange, yellow, green, blue, purple, pink, gray
    }

    let id: UUID
    /// Such as "P20". Nil shows the range.
    var name: String?
    var smallest: Volume
    var largest: Volume
    /// Nil until the person picks one. Codes differ between makers and labs, so it is never guessed.
    var color: Color?

    init(id: UUID = UUID(), name: String? = nil, smallest: Volume, largest: Volume, color: Color? = nil) {
        self.id = id
        self.name = name
        self.smallest = smallest
        self.largest = largest
        self.color = color
    }

    func takes(_ volume: Volume) -> Bool {
        volume.baseValue > 0 && !BenchKit.isLess(volume, smallest) && !BenchKit.isLess(largest, volume)
    }

    /// True when nothing tells the two apart.
    func looksLike(_ other: Pipette) -> Bool {
        name?.lowercased() == other.name?.lowercased() && smallest == other.smallest && largest == other.largest
            && color == other.color
    }
}

extension [Pipette] {
    /// Smallest first, the way they hang on a stand.
    var inOrder: [Pipette] { sorted { ($0.largest.baseValue, $0.smallest.baseValue) < ($1.largest.baseValue, $1.smallest.baseValue) } }
}
