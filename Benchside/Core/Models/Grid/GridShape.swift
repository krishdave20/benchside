/// A grid of places, such as wells or tubes. A tracker, a plate map and a checklist can all sit
/// on one. `Well` gives the position.
struct GridShape: Hashable, Codable, Sendable {
    /// The largest one drawn is a 384 well plate.
    static let rowLimit = 1...16
    static let columnLimit = 1...24

    let rows: Int
    let columns: Int

    init(rows: Int, columns: Int) {
        self.rows = min(max(rows, Self.rowLimit.lowerBound), Self.rowLimit.upperBound)
        self.columns = min(max(columns, Self.columnLimit.lowerBound), Self.columnLimit.upperBound)
    }

    /// Goes through the same limits, so a damaged file cannot ask for a million wells.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(rows: values.decode(Int.self, forKey: .rows), columns: values.decode(Int.self, forKey: .columns))
    }

    var count: Int { rows * columns }

    func contains(_ well: Well) -> Bool { (0..<rows).contains(well.row) && (0..<columns).contains(well.column) }

    /// "9x9", for remembering a size.
    var text: String { "\(rows)x\(columns)" }

    init?(text: String) {
        let numbers = text.split(separator: "x").compactMap { Int($0) }
        guard numbers.count == 2, Self.rowLimit.contains(numbers[0]), Self.columnLimit.contains(numbers[1]) else { return nil }
        self.init(rows: numbers[0], columns: numbers[1])
    }

    /// Every place, in the order someone fills them.
    func wells(_ direction: FillDirection) -> [Well] {
        switch direction {
        case .acrossRows: (0..<rows).flatMap { row in (0..<columns).map { Well(row: row, column: $0) } }
        case .downColumns: (0..<columns).flatMap { column in (0..<rows).map { Well(row: $0, column: column) } }
        }
    }
}

enum FillDirection: String, Codable, CaseIterable, Sendable {
    /// A1, A2, A3
    case acrossRows
    /// A1, B1, C1
    case downColumns
}
