import Foundation

/// Splits pasted text into a name, a materials list and steps.
struct ProtocolSplitter {
    private(set) var name: String?
    private(set) var steps: [DraftStep] = []
    private(set) var materials: MaterialsList?

    /// Headings and tables that belong to the next step.
    private var section: [String] = []
    /// The indent of the last list item, for lines that belong under it.
    private var itemIndent: Int?
    /// The last number, as in [1] or [1, 2].
    private var path: [Int] = []
    /// The lettered lists that are open, outermost first.
    private var letters: [(series: String, position: Int)] = []
    private var isNumbered = false
    /// Most of it is in capitals, so capitals say nothing about a line.
    private var isShouted = false

    static func split(_ text: String) -> ProtocolSplitter {
        let lines = WrappedLines.joinPaste(text).components(separatedBy: .newlines).filter { line in
            let text = plain(line)
            return text.isEmpty || !isDecoration(text)
        }
        var splitter = ProtocolSplitter()
        splitter.isNumbered = lines.count { if case .number = ListMarker(plain($0))?.kind { true } else { false } } >= 2
        let words = lines.map(plain).filter { !$0.isEmpty }
        splitter.isShouted = words.count { ListMarker($0) == nil && ProtocolHeading($0)?.isOnlyLoud == true } * 2 > words.count
        let title = splitter.takeTitle(lines)
        let rest = title.map { Array(lines[($0 + 1)...]) } ?? lines
        if let list = materials(in: rest) {
            var main = splitter
            main.read(Array(rest[..<list.lines.lowerBound] + rest[list.lines.upperBound...]))
            // Something has to be left to do. Otherwise the list was the steps.
            if !main.steps.isEmpty {
                main.materials = list.found
                return main
            }
        }
        splitter.read(rest)
        return splitter
    }

    // MARK: Lines

    private mutating func read(_ lines: [String]) {
        var index = 0
        while index < lines.count {
            let end = lines[index...].firstIndex { DraftTable.cells(Self.plain($0)) == nil } ?? lines.count
            if let table = DraftTable(lines[index..<end].map(Self.plain)[...]) {
                add(table, isAll: steps.isEmpty && !lines[end...].contains { !$0.isBlank && ProtocolHeading(Self.plain($0)) == nil })
                index = end
            } else {
                read(lines[index], after: lines[(index + 1)...])
                index += 1
            }
        }
        // A heading with nothing under it. Shown as a step, so that no line goes missing.
        steps += section.map { DraftStep($0) }
        section = []
    }

    private mutating func read(_ line: String, after: ArraySlice<String>) {
        let text = Self.plain(line)
        guard !text.isEmpty else { return }
        let indent = line.prefix(while: \.isWhitespace).reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
        let isUnder = itemIndent.map { indent >= $0 + 2 } ?? false
        let marker = ListMarker(text) ?? ListMarker.path(text, after: path) ?? letter(text, after: after)
        // A tab between two words, outside a table.
        let words = (marker?.text ?? text).split(separator: "\t").map { String($0).trimmed }.joined(separator: " ")
        switch marker?.kind {
        case .number(let number):
            add(words, label: isUnder ? path.map(String.init).joined(separator: ".") + ".\(number)" : String(number), isSub: isUnder)
            guard !isUnder else { return }
            (path, letters, itemIndent) = ([number], [], indent)
        case .path(let new):
            add(words, label: new.map(String.init).joined(separator: "."), isSub: true)
            (path, letters, itemIndent) = (new, [], indent)
        case .letter:
            let above = path.map(String.init).joined(separator: ".")
            add(words, label: above + letters.map { Self.name($0) }.joined(), isSub: true)
        case .bullet(let bullet):
            guard !isUnder else { return note(words) }
            add(words, follows: bullet)
            itemIndent = indent
        case nil:
            if let heading = ProtocolHeading(text), !isUnder, !(isShouted && heading.isOnlyLoud), after.contains(where: { !$0.isBlank }) || heading.isMarkdown {
                return open(heading)
            }
            guard !isUnder else { return note(words) }
            add(words)
            itemIndent = nil
        }
    }

    private mutating func open(_ heading: ProtocolHeading) {
        if heading.isMarkdown, !heading.isKnown, name == nil, steps.isEmpty, section.isEmpty {
            name = heading.text
        } else {
            section.append(heading.text)
        }
        (itemIndent, letters) = (nil, [])
    }

    private mutating func add(_ text: String, label: String? = nil, follows bullet: Character? = nil, isSub: Bool = false) {
        guard !text.isEmpty else { return }
        // "3. Do these in order:" only says what the steps under it are for.
        if isSub, section.isEmpty, let parent = steps.last, let above = parent.label, let label, label != above, label.hasPrefix(above),
            parent.name.hasSuffix(":"), !parent.hasNumbers {
            section = [parent.notes, parent.name].filter { !$0.isEmpty }
            steps.removeLast()
        }
        var step = DraftStep(text, follows: bullet)
        step.label = label
        step.notes = section.joined(separator: "\n")
        section = []
        steps.append(step)
    }

    private mutating func note(_ text: String) {
        guard let last = steps.indices.last else { return add(text) }
        steps[last].notes += (steps[last].notes.isEmpty ? "" : "\n") + text
    }

    // MARK: Lettered steps

    /// A letter counts only as part of a list, so "E. coli" keeps its E.
    private mutating func letter(_ text: String, after: ArraySlice<String>) -> ListMarker? {
        let readings = ListMarker.letters(text)
        for reading in readings {
            guard case .letter(let series, let position) = reading.kind,
                let open = letters.lastIndex(where: { $0.series == series && $0.position == position - 1 }) else { continue }
            letters = letters[..<open] + [(series, position)]
            return reading
        }
        for reading in readings {
            guard case .letter(let series, 1) = reading.kind, Self.goesOn(series, in: after) else { continue }
            letters.append((series, 1))
            return reading
        }
        return nil
    }

    /// True if the second of the series comes before the next number.
    private static func goesOn(_ series: String, in lines: ArraySlice<String>) -> Bool {
        for line in lines {
            let text = plain(line)
            if case .number = ListMarker(text)?.kind { return false }
            if ListMarker.letters(text).contains(where: { $0.kind == .letter(series: series, position: 2) }) { return true }
        }
        return false
    }

    private static func name(_ letter: (series: String, position: Int)) -> String {
        if letter.series.contains("i") { return ListMarker.roman[letter.position - 1] }
        let first: UInt8 = letter.series.contains("a") ? 96 : 64
        return String(UnicodeScalar(first + UInt8(letter.position)))
    }

    // MARK: Tables

    private mutating func add(_ table: DraftTable, isAll: Bool) {
        if !isNumbered, steps.isEmpty, let numbered = table.numbered {
            if let heading = numbered.heading { section.append(heading) }
            for step in numbered.steps { add(step.text, label: step.label) }
        } else if isAll {
            for line in table.lines { add(line) }
        } else if steps.isEmpty || !section.isEmpty {
            section += table.lines
        } else {
            for line in table.lines { note(line) }
        }
    }

    // MARK: The start

    /// The first line, if it stands alone above a list or a heading. Returns where it was.
    private mutating func takeTitle(_ lines: [String]) -> Int? {
        guard let first = lines.firstIndex(where: { !$0.isBlank }),
            let second = lines[(first + 1)...].firstIndex(where: { !$0.isBlank }) else { return nil }
        let (title, next) = (Self.plain(lines[first]), Self.plain(lines[second]))
        let reading = DraftStep(title)
        guard ListMarker(title) == nil, ListMarker.letters(title).isEmpty, ProtocolHeading(title) == nil, title.count <= 80,
            !title.contains("\t"), title.last.map({ !".,;!?".contains($0) }) == true,
            !reading.hasNumbers,
            ListMarker(next)?.kind == .number(1) || ProtocolHeading(next)?.isKnown == true
        else { return nil }
        name = title
        return first
    }

    /// A materials list and the lines it takes up, if it comes before the steps and it is clear
    /// where it ends.
    private static func materials(in lines: [String]) -> (lines: Range<Int>, found: MaterialsList)? {
        let texts = lines.map(plain)
        func number(_ index: Int) -> Int? {
            if case .number(let number) = ListMarker(texts[index])?.kind { number } else { nil }
        }
        guard let start = texts.indices.first(where: { ProtocolHeading(texts[$0])?.isMaterials == true || number($0) != nil }),
            let heading = ProtocolHeading(texts[start]) else { return nil }
        var last: Int?
        var end = (start + 1..<texts.count).first { index in
            if let found = ProtocolHeading(texts[index]) { return !found.isMaterials }
            defer { last = number(index) ?? last }
            // A numbered list that starts here, or starts again.
            return number(index) == 1 && (last != nil || texts[start + 1..<index].contains { !$0.isEmpty })
        }
        if end == nil {
            // With no other sign, a gap after the first items ends the list.
            let first = (start + 1..<texts.count).first { !texts[$0].isEmpty }
            end = first.flatMap { first in (first..<texts.count).first { texts[$0].isEmpty } }
        }
        guard let end, texts[end...].contains(where: { !$0.isEmpty }) else { return nil }
        let items = texts[start + 1..<end].filter { !$0.isEmpty }.map { text in
            DraftStep(DraftTable.cells(text).map(DraftTable.text) ?? ProtocolHeading(text)?.text ?? ListMarker(text)?.text ?? text)
        }
        return items.isEmpty ? nil : (start..<end, MaterialsList(heading: heading.text, items: items))
    }

    // MARK: Text

    /// Without the marks Markdown uses for bold and code. Single stars and underscores stay,
    /// since they also turn up in names.
    private static func plain(_ line: String) -> String {
        line.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "")
            .replacingOccurrences(of: "`", with: "").trimmed
    }

    /// A ruled line, or the row of dashes under a table's heading.
    private static func isDecoration(_ text: String) -> Bool {
        text.allSatisfy { "-*_=|: ".contains($0) }
    }
}
