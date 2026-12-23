import Foundation

/// The list in some calculators: the enzymes of a digest, or what is in a recipe.
extension CalculatorForm {
    var hasRows: Bool { !calculator.rowLines.isEmpty }
    var rows: [Row] { entries.rows ?? [] }

    /// A row nobody has typed in is not missing anything.
    var filledRows: [Row] { rows.filter { !$0.isBlank } }

    mutating func addRow() {
        // The units of the row above, since a recipe tends to stay in grams.
        let last = rows.last
        entries.rows = rows + [Row(id: (rows.map(\.id).max() ?? -1) + 1, units: last?.units ?? [:])]
    }

    mutating func removeRow(_ id: Int) {
        entries.rows?.removeAll { $0.id == id }
        if rows.isEmpty { addRow() }
    }

    /// A row without a name is known by its number once there are several.
    func name(_ row: Row) -> String {
        if let name = row.name.nilIfBlank { return name.trimmed }
        guard rows.count > 1, let index = rows.firstIndex(where: { $0.id == row.id }) else { return "" }
        return String(index + 1)
    }

    mutating func rename(row id: Int, to name: String) { change(row: id) { $0.name = name } }

    // MARK: Numbers and units, in a row or outside one

    func text(_ field: Field, row: Int?) -> String {
        guard let row else { return text(field) }
        return rows.first { $0.id == row }?.text[field.rawValue] ?? ""
    }

    mutating func setText(_ text: String, for field: Field, row: Int?) {
        guard let row else { return setText(text, for: field) }
        change(row: row) { $0.text[field.rawValue] = text }
    }

    func unit(_ line: FormLine, row: Int?) -> UnitChoice? {
        guard let row else { return unit(line) }
        let symbol = rows.first { $0.id == row }?.units[line.field.rawValue]
        return line.units.first { $0.symbol == symbol } ?? line.units.first
    }

    mutating func setUnit(_ unit: UnitChoice, for line: FormLine, row: Int?) {
        guard let row else { return setUnit(unit, for: line) }
        change(row: row) { $0.units[line.field.rawValue] = unit.symbol }
    }

    private mutating func change(row id: Int, _ change: (inout Row) -> Void) {
        guard var rows = entries.rows, let index = rows.firstIndex(where: { $0.id == id }) else { return }
        change(&rows[index])
        entries.rows = rows
    }
}

/// One place in the form that can be typed in.
enum FormSpot: Hashable {
    case line(Field)
    case name(row: Int)
    case row(Int, Field)
}

extension CalculatorForm {
    /// Every place to type, from top to bottom, for the Next button.
    var spots: [FormSpot] {
        let typed = lines.filter { if case .choice = $0.entry { false } else { true } }
        return typed.map { .line($0.field) } + rows.flatMap { row in
            [.name(row: row.id)] + calculator.rowLines.map { .row(row.id, $0.field) }
        }
    }
}
