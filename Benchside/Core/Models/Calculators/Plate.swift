/// Plate sizes. The raw value is the number of wells.
enum PlateFormat: Int, CaseIterable, Codable, Sendable {
    case wells6 = 6, wells12 = 12, wells24 = 24, wells48 = 48, wells96 = 96, wells384 = 384

    var rows: Int {
        switch self {
        case .wells6: 2
        case .wells12: 3
        case .wells24: 4
        case .wells48: 6
        case .wells96: 8
        case .wells384: 16
        }
    }

    var columns: Int { rawValue / rows }
}

/// A position on a plate, counted from zero. Row 0, column 0 is A1.
struct Well: Hashable, Codable, Sendable {
    let row: Int
    let column: Int

    var name: String {
        let letters = Array("ABCDEFGHIJKLMNOP")
        let letter = letters.indices.contains(row) ? String(letters[row]) : "?"
        return "\(letter)\(column + 1)"
    }
}
