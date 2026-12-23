import Foundation

/// Copied text as rows. It reads what copying a table from Notion or a spreadsheet gives (tabs),
/// Markdown tables, CSV, lists with bullets, boxes or numbers, and plain lines.
///
/// Whatever does not become a row is in `leftOut` or counted in `cut`, so the screen can say so.
struct PastedTable: Hashable, Sendable {
    struct Row: Hashable, Sendable, Identifiable {
        /// Its place in the text. It stays the same when the first row turns into titles and back.
        let id: Int
        var cells: [String]
        /// How many lines of a list it sits under. 0 in a table.
        var depth = 0
        /// From a list with boxes to tick.
        var isTicked = false
        /// A Markdown heading, such as "## Freezer 2".
        var isHeading = false
    }

    enum Cut: Hashable, Sendable {
        case characters
        /// This many rows were not read.
        case rows(Int)
    }

    static let mostRows = 300
    static let mostCharacters = 100_000
    /// Cells after this many are joined into the last one, so none is lost.
    static let mostColumns = 20

    private(set) var titles: Row?
    private(set) var rows: [Row] = []
    /// Lines around a table, and the addresses of links whose words were kept.
    private(set) var leftOut: [String] = []
    private(set) var cut: Cut?

    var width: Int { max(titles?.cells.count ?? 0, rows.map(\.cells.count).max() ?? 0) }
    var isTable: Bool { width > 1 }

    /// `areTitles` says whether a first row names columns. What counts depends on what is pasted.
    init(_ text: String, areTitles: ([String]) -> Bool = { _ in false }) {
        var text = Self.plain(text)
        if text.count > Self.mostCharacters {
            text = String(text.prefix(Self.mostCharacters))
            // Half a line could hold half a number.
            if let end = text.lastIndex(of: "\n") { text = String(text[..<end]) }
            cut = .characters
        }
        let lines = text.components(separatedBy: "\n")
        if let table = MarkdownTable(lines) {
            leftOut = table.around
            fill(table.rows.map { ($0, 0, false, false) })
            if table.hasTitles || rows.first.map({ areTitles($0.cells) }) == true { setTitles(true) }
        } else if let cells = Self.tabs(text, lines) ?? Self.commas(text, areTitles) {
            // A line of its own over the table is its name.
            let start = cells.firstIndex { $0.count > 1 } ?? 0
            leftOut = cells[..<start].flatMap(\.self)
            fill(cells[start...].map { ($0, 0, false, false) })
            if rows.first.map({ areTitles($0.cells) }) == true { setTitles(true) }
        } else {
            fill(Self.list(lines))
            if rows.count > 1, let first = rows.first, !first.isHeading, areTitles(first.cells) { setTitles(true) }
        }
    }

    /// Makes the first row the titles, or a row again.
    mutating func setTitles(_ on: Bool) {
        if on, titles == nil, !rows.isEmpty {
            titles = rows.removeFirst()
        } else if !on, let row = titles {
            titles = nil
            rows.insert(row, at: 0)
        }
    }

    private mutating func fill(_ found: [(cells: [String], depth: Int, isTicked: Bool, isHeading: Bool)]) {
        let found = found.filter { !$0.cells.allSatisfy(\.isBlank) }
        // One more, because the first may turn out to be titles.
        if found.count > Self.mostRows + 1 { cut = .rows(found.count - Self.mostRows - 1) }
        let kept = found.prefix(Self.mostRows + 1)
        let width = min(Self.mostColumns, kept.map(\.cells.count).max() ?? 0)
        rows = kept.enumerated().map { index, row in
            var cells = row.cells.map { tidy($0) }
            if cells.count > width {
                cells[width - 1] = cells[(width - 1)...].filter { !$0.isEmpty }.joined(separator: "; ")
                cells.removeSubrange(width...)
            }
            cells += Array(repeating: "", count: width - cells.count)
            return Row(id: index, cells: cells, depth: row.depth, isTicked: row.isTicked, isHeading: row.isHeading)
        }.filter { !$0.cells.allSatisfy(\.isEmpty) }
    }

    // MARK: One cell

    /// Takes off what only Markdown needs. The address of a link goes to `leftOut`.
    private mutating func tidy(_ cell: String) -> String {
        var text = cell.replacing(/<br\s*\/?>/.ignoresCase(), with: "\n")
        for match in text.matches(of: /\[([^\]]+)\]\((https?:\/\/[^)\s]+)\)/).reversed() {
            leftOut.append(String(match.2))
            text.replaceSubrange(match.range, with: match.1)
        }
        // A link to another page comes out of Notion as "Freezer 2 (https://...)".
        for match in text.matches(of: /\s*\((https?:\/\/[^)\s]+)\)/).reversed() where match.range.lowerBound > text.startIndex {
            leftOut.append(String(match.1))
            text.removeSubrange(match.range)
        }
        text = text.trimmed
        for mark in ["**", "__", "`"] where text.count > 2 * mark.count && text.hasPrefix(mark) && text.hasSuffix(mark) {
            let inner = text.dropFirst(mark.count).dropLast(mark.count)
            if !inner.contains(mark) { text = String(inner).trimmed }
        }
        // "n/a" and a lone dash are how people leave a cell empty.
        return text.wholeMatch(of: /[-\u{2013}\u{2014}]+|n\/a/.ignoresCase()) == nil ? text : ""
    }

    private static func plain(_ text: String) -> String {
        text.replacing("\r\n", with: "\n").replacing("\r", with: "\n").replacing("\u{2028}", with: "\n")
            .replacing("\u{00A0}", with: " ").replacing("\u{202F}", with: " ")
            .replacing("\u{FEFF}", with: "").replacing("\u{200B}", with: "")
    }

    // MARK: Tables

    /// Nil unless half of the lines have cells side by side. A tab after "1." belongs to a list.
    private static func tabs(_ text: String, _ lines: [String]) -> [[String]]? {
        guard text.contains("\t") else { return nil }
        let rows = cells(in: text, between: "\t").filter { !$0.allSatisfy(\.isBlank) }
        let wide = rows.count { row in
            let filled = row.map(\.trimmed).filter { !$0.isEmpty }
            return filled.count > 2 || filled.count == 2 && filled[0].wholeMatch(of: /\d{1,3}[.)]|[-*+\u{2022}]/) == nil
        }
        return wide > 0 && wide * 2 >= rows.count ? rows : nil
    }

    /// Commas are also in ordinary lines, such as "Tips, 200 µL". They only make a table under titles
    /// the app knows, or if every line has the same number of them with no space after any.
    private static func commas(_ text: String, _ areTitles: ([String]) -> Bool) -> [[String]]? {
        for mark in [",", ";"] as [Character] where text.contains(mark) {
            let rows = cells(in: text, between: mark).filter { !$0.allSatisfy(\.isBlank) }
            guard rows.count > 1, let first = rows.first, first.count > 1 else { continue }
            if areTitles(first.map(\.trimmed)) { return rows }
            if first.count > 2, rows.allSatisfy({ $0.count == first.count }), !text.contains("\(mark) ") { return rows }
        }
        return nil
    }

    /// Cells in quotes can hold the separator and line breaks, the way spreadsheets write them. A
    /// quote that never closes is only a quote, as in 5" plates.
    static func cells(in text: String, between separator: Character) -> [[String]] {
        let text = Array(text)
        var rows: [[String]] = [[]]
        var cell = ""
        var index = 0
        func endOfQuote(from start: Int) -> Int? {
            var index = start
            while index < text.count {
                if text[index] == "\"" {
                    if index + 1 < text.count, text[index + 1] == "\"" { index += 2; continue }
                    return index + 1 == text.count || text[index + 1] == separator || text[index + 1] == "\n" ? index : nil
                }
                index += 1
            }
            return nil
        }
        while index < text.count {
            let character = text[index]
            if character == "\"", cell.isBlank, let end = endOfQuote(from: index + 1) {
                cell = String(text[(index + 1)..<end]).replacing("\"\"", with: "\"")
                index = end
            } else if character == separator {
                rows[rows.count - 1].append(cell)
                cell = ""
            } else if character == "\n" {
                rows[rows.count - 1].append(cell)
                rows.append([])
                cell = ""
            } else {
                cell.append(character)
            }
            index += 1
        }
        rows[rows.count - 1].append(cell)
        return rows
    }

    // MARK: Lists

    private static func list(_ lines: [String]) -> [(cells: [String], depth: Int, isTicked: Bool, isHeading: Bool)] {
        var indents: [Int] = []
        return lines.compactMap { line in
            guard !line.isBlank, line.trimmed.wholeMatch(of: /(?:-{3,}|\*{3,}|_{3,}|`{3,}\w*)/) == nil else { return nil }
            if let heading = line.trimmed.wholeMatch(of: /#{1,6}\s+(.+)/) {
                indents = []
                return ([String(heading.1)], 0, false, true)
            }
            let indent = line.prefix { $0 == " " || $0 == "\t" }.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
            while let last = indents.last, last >= indent { indents.removeLast() }
            indents.append(indent)
            let (text, isTicked) = item(line)
            return ([text], indents.count - 1, isTicked, false)
        }
    }

    /// The words of one line of a list, without its bullet, number or box.
    static func item(_ line: String) -> (text: String, isTicked: Bool) {
        let line = line.trimmed
        if let box = line.firstMatch(of: /^(?:[-*+\u{2022}]\s+)?(?:\[([ xX]?)\]|([\u{2610}\u{2611}\u{2612}]))\s+/) {
            let isTicked = box.1.map { $0.lowercased() == "x" } ?? (box.2 != "\u{2610}")
            return (String(line[box.range.upperBound...]).trimmed, isTicked)
        }
        return (ListMarker(line)?.text ?? line, false)
    }

    /// Each line of some text as words, such as what is in a kit.
    static func words(_ text: String) -> [String] {
        text.split(whereSeparator: \.isNewline).compactMap { item(String($0)).text.nilIfBlank }
    }
}

/// The first table in some Markdown, and the lines around it.
private struct MarkdownTable {
    var rows: [[String]] = []
    var around: [String] = []
    var hasTitles = false

    init?(_ lines: [String]) {
        let rule = lines.indices.dropFirst().first { Self.isRule(lines[$0]) && lines[$0 - 1].contains("|") }
        guard let start = rule.map({ $0 - 1 }) ?? lines.indices.dropLast().first(where: { Self.isRow(lines[$0]) && Self.isRow(lines[$0 + 1]) })
        else { return nil }
        hasTitles = rule != nil
        var end = start
        while end < lines.count, !lines[end].isBlank, lines[end].contains("|") { end += 1 }
        rows = lines[start..<end].filter { !Self.isRule($0) }.map(Self.cells)
        around = (lines[..<start] + lines[end...]).compactMap(\.nilIfBlank)
    }

    private static func isRow(_ line: String) -> Bool { line.trimmed.hasPrefix("|") && line.trimmed.count > 1 }

    /// The line under the titles: "|---|:---:|".
    private static func isRule(_ line: String) -> Bool {
        line.contains("|") && line.contains("-") && line.trimmed.wholeMatch(of: /\|?(?:\s*:?-+:?\s*\|)*(?:\s*:?-+:?\s*)?/) != nil
    }

    private static func cells(_ line: String) -> [String] {
        // A bar inside a cell is written \|.
        var text = line.trimmed.replacing("\\|", with: "\u{1}")
        if text.hasPrefix("|") { text.removeFirst() }
        if text.hasSuffix("|") { text.removeLast() }
        return text.components(separatedBy: "|").map { $0.replacing("\u{1}", with: "|").trimmed }
    }
}
