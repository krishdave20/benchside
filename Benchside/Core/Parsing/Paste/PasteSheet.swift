import Foundation

/// Pasted text on its way into a list: how it was read, and everything the person has said about it.
/// Nothing in it is saved.
struct PasteSheet: Hashable, Sendable {
    struct Column: Identifiable, Hashable, Sendable {
        let id: Int
        var title: String?
        var field: PasteField
        /// The first cell with something in it, to know the column by if it has no title.
        var example: String?
    }

    let kind: PasteKind
    private(set) var table: PastedTable
    private(set) var columns: [Column] = []
    /// What the person typed for a row, in place of what was pasted.
    private(set) var answers: [PastedTable.Row.ID: [PasteField: String]] = [:]
    /// Only what the person chose. Rows that are saved already start out skipped by themselves.
    private(set) var skips: [PastedTable.Row.ID: Bool] = [:]
    /// Which number comes first in dates like 03/04/26. Nil until the person says.
    var order: DayOrder?
    /// For numbers with no unit, and for a bare %. Nil until the person says.
    var unit: String?
    var percent: String?
    /// Makes the locations that are not saved yet.
    var addsLocations = true

    init(_ text: String, kind: PasteKind) {
        self.kind = kind
        table = PastedTable(text) { kind.areTitles($0) }
        matchColumns()
    }

    var isEmpty: Bool { table.rows.isEmpty }
    var hasTitles: Bool { table.titles != nil }

    /// Whether the first row names the columns. The columns are matched again.
    mutating func setTitles(_ on: Bool) {
        guard on != hasTitles else { return }
        table.setTitles(on)
        matchColumns()
    }

    /// Each field has one column, so the one that had it before goes back to being extra text.
    mutating func set(_ field: PasteField, for column: Column.ID) {
        guard columns.indices.contains(column) else { return }
        if field != .note, field != .leftOut {
            for index in columns.indices where columns[index].field == field { columns[index].field = extra }
        }
        columns[column].field = field
    }

    mutating func answer(_ row: PastedTable.Row.ID, _ field: PasteField, _ text: String?) { answers[row, default: [:]][field] = text }
    mutating func skip(_ row: PastedTable.Row.ID, _ isSkipped: Bool) { skips[row] = isSkipped }

    /// Text without a place of its own is kept if the thing has a note, and otherwise listed.
    private var extra: PasteField { kind.hasNote ? .note : .leftOut }

    // MARK: Matching

    private mutating func matchColumns() {
        let titles = table.titles?.cells
        var fields: [PasteField?] = titles.map(kind.match) ?? []
        fields += Array(repeating: nil, count: table.width - fields.count)
        if titles == nil { guessFields(&fields) }
        columns = fields.enumerated().map { index, field in
            let cells = table.rows.map { $0.cells[index] }
            // 1, 2, 3 down the side says nothing about the things.
            let isCount = field == nil && cells.count > 1 && cells.enumerated().allSatisfy { Int($1.trimmed) == $0 + 1 }
            return Column(
                id: index, title: titles?[index].nilIfBlank, field: field ?? (isCount ? .leftOut : extra),
                example: cells.first { !$0.isEmpty })
        }
    }

    /// With no titles, a column is only taken for what every cell in it plainly is. The first one
    /// that is neither numbers nor blank is the name.
    private func guessFields(_ fields: inout [PasteField?]) {
        let units = PastedAmount.Units(allowed: kind.units)
        for index in fields.indices {
            let cells = table.rows.map { $0.cells[index] }.filter { !$0.isEmpty }
            guard !cells.isEmpty else { continue }
            if fields.count > 1, kind.fields.contains(.amount), !fields.contains(.amount), cells.allSatisfy({ Self.isAmount($0, units) }) {
                fields[index] = .amount
            } else if fields.count > 1, kind.fields.contains(.spot), !fields.contains(.spot), cells.allSatisfy({ Self.well($0) != nil }) {
                fields[index] = .spot
            } else if !fields.contains(.name), !cells.allSatisfy({ $0.allSatisfy(\.isNumber) }) {
                fields[index] = .name
            }
        }
        // Then they are all numbers, or all look like amounts. A list still needs names.
        if !fields.contains(.name), !fields.isEmpty { fields[0] = .name }
    }

    private static func isAmount(_ cell: String, _ units: PastedAmount.Units) -> Bool {
        switch PastedAmount(cell, units: units) {
        case .read(_, _, let rest): rest == nil
        case .percent: true
        default: false
        }
    }

    /// "C4" and nothing else.
    static func well(_ cell: String) -> Well? {
        guard let words = SpotWords(cell), words.place == nil, case .well(let well) = words.spot,
            cell.trimmed.wholeMatch(of: /[A-Pa-p]\s?0?\d{1,2}/) != nil
        else { return nil }
        return well
    }

    // MARK: Reading a row

    func column(_ field: PasteField) -> Column? { columns.first { $0.field == field } }

    /// What the person typed, or what the column says. Nil if it is blank.
    func text(_ row: PastedTable.Row, _ field: PasteField) -> String? {
        if let typed = answers[row.id]?[field] { return typed.nilIfBlank }
        return column(field).flatMap { row.cells[$0.id].nilIfBlank }
    }

    /// The same on one line.
    func line(_ row: PastedTable.Row, _ field: PasteField) -> String? { text(row, field).map(Self.oneLine) }

    /// "Supplier: Example" for each column that goes into the note. A column called Notes is only its words.
    func extras(_ row: PastedTable.Row) -> [String] {
        columns.filter { $0.field == .note }.compactMap { column in labeled(row, column) }
    }

    /// What the person, or the kind of list, has no use for in this row. The count down the side is not worth a line.
    func leftOut(_ row: PastedTable.Row) -> [String] {
        kind.hasNote ? [] : columns.filter { $0.field == .leftOut }.compactMap { labeled(row, $0) }
    }

    /// Whole columns that are not saved.
    var leftOutColumns: [Column] { columns.filter { $0.field == .leftOut } }

    /// A cell with the title of its column, for text that could not be used as what it is.
    func labeled(_ row: PastedTable.Row, _ field: PasteField) -> String? { column(field).flatMap { labeled(row, $0) } }

    private func labeled(_ row: PastedTable.Row, _ column: Column) -> String? {
        guard let text = row.cells[column.id].nilIfBlank.map(Self.oneLine) else { return nil }
        guard let title = column.title, !["note", "notes", "comment", "comments"].contains(PasteTitle(title).words) else { return text }
        return "\(title): \(text)"
    }

    static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).map { String($0).trimmed }.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// The amount in its column, with the unit from the row, the title or the person.
    func amount(_ row: PastedTable.Row) -> PastedAmount {
        PastedAmount(text(row, .amount) ?? "", units: units(row))
    }

    func units(_ row: PastedTable.Row) -> PastedAmount.Units {
        let own = answers[row.id]?[.unit]
        let title = column(.amount)?.title.flatMap { PasteTitle($0).unit }
        // A title such as "µL" is all unit.
            ?? column(.amount)?.title.flatMap { PastedAmount.symbol($0, allowed: kind.units) }
        let written = [text(row, .unit), title].compactMap(\.self).first { PastedAmount.symbol($0, allowed: kind.units) != nil }
        return PastedAmount.Units(allowed: kind.units, plain: own ?? written ?? unit, percent: own ?? percent)
    }

    func day(_ row: PastedTable.Row, _ field: PasteField) -> PastedDay { PastedDay(text(row, field) ?? "", order: order) }
}
