import Foundation

/// Rows copied from a spreadsheet, a document or Markdown.
struct DraftTable: Hashable {
    let rows: [[String]]

    /// Nil unless there are at least two rows side by side.
    init?(_ lines: ArraySlice<String>) {
        rows = lines.compactMap(Self.cells)
        guard rows.count >= 2, rows.count == lines.count else { return nil }
    }

    /// The cells of one row, or nil for any other line. A tab after "1." is part of the list.
    static func cells(_ line: String) -> [String]? {
        let text = line.trimmed
        let cells: [String]
        if text.hasPrefix("|") {
            cells = text.split(separator: "|", omittingEmptySubsequences: false).map { String($0).trimmed }
        } else {
            guard ListMarker(text) == nil, ListMarker.letters(text).isEmpty else { return nil }
            cells = text.components(separatedBy: "\t").map(\.trimmed)
        }
        return cells.count(where: { !$0.isEmpty }) >= 2 ? cells : nil
    }

    static func text(_ cells: [String]) -> String { cells.filter { !$0.isEmpty }.joined(separator: " | ") }

    var lines: [String] { rows.map(Self.text) }

    /// The rows as steps, if the first column counts 1, 2, 3. The first row may be a heading.
    var numbered: (heading: String?, steps: [(label: String, text: String)])? {
        let hasHeading = Self.number(rows[0]) == nil
        let body = hasHeading ? Array(rows.dropFirst()) : rows
        guard body.count >= 2, body.enumerated().allSatisfy({ Self.number($1) == $0 + 1 }) else { return nil }
        let heading = hasHeading ? rows[0] : nil
        let steps = body.enumerated().map { index, row in
            let cells = row.enumerated().dropFirst().map { column, cell in
                // "Time (min)" over "5": the number needs its heading to mean anything.
                guard let title = heading.flatMap({ $0.indices.contains(column) ? $0[column] : nil }), !title.isEmpty,
                    cell.wholeMatch(of: /[\d.,–-]+/) != nil
                else { return cell }
                return "\(title): \(cell)"
            }
            return (String(index + 1), Self.text(cells))
        }
        return (heading.map(Self.text), steps)
    }

    private static func number(_ row: [String]) -> Int? {
        row.first.flatMap { $0.wholeMatch(of: /(\d{1,3})[.)]?/) }.flatMap { Int($0.1) }
    }
}
