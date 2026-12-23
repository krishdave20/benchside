import Foundation

/// A concentration, volume or mass in pasted text. A number counts only with a unit that somebody
/// wrote. Anything doubtful stays as text and is asked about.
enum PastedAmount: Hashable, Sendable {
    case none
    /// `rest` is what else was in the cell, such as "in water".
    case read(Double, unit: String, rest: String?)
    case noUnit(Double)
    /// By weight or by volume?
    case percent(Double)
    case unclear(String)

    /// What the person has said about units, or what stands in the title.
    struct Units: Hashable, Sendable {
        var allowed: [String]
        /// For a number with none.
        var plain: String?
        /// For a bare %.
        var percent: String?
    }

    init(_ cell: String, units: Units, locale: Locale = .autoupdatingCurrent) {
        guard let cell = cell.nilIfBlank else { self = .none; return }
        if let number = Self.number(cell, locale: locale) {
            self = Self.make(number, units.plain.flatMap { Self.symbol($0, allowed: units.allowed) }, units, rest: nil)
            return
        }
        let found = Self.find(in: cell, allowed: units.allowed, locale: locale)
        guard found.count == 1, let only = found.first, let number = only.number else { self = .unclear(cell); return }
        var rest = cell
        rest.removeSubrange(only.range)
        // "5 to 10 mg/mL" and "50 mg/mL, 2 tubes" are not one plain amount.
        guard !rest.contains(where: \.isNumber) else { self = .unclear(cell); return }
        self = Self.make(number, only.unit, units, rest: Self.trimmed(rest))
    }

    private static func make(_ number: Double, _ unit: String?, _ units: Units, rest: String?) -> PastedAmount {
        guard let unit else { return .noUnit(number) }
        guard unit == "%" else { return .read(number, unit: unit, rest: rest) }
        guard let percent = units.percent, units.allowed.contains(percent) else { return .percent(number) }
        return .read(number, unit: percent, rest: rest)
    }

    /// A name with its strength in it, such as "Kanamycin 50 mg/mL, box 2". Nil unless there is
    /// exactly one. Words after a comma or a bracket are a note, and other words belong to the name.
    static func split(name: String, units: Units, locale: Locale = .autoupdatingCurrent) -> (name: String, amount: PastedAmount, note: String?)? {
        let found = find(in: name, allowed: units.allowed, locale: locale)
        guard found.count == 1, let only = found.first, let number = only.number else { return nil }
        var before = String(name[..<only.range.lowerBound])
        var after = String(name[only.range.upperBound...])
        if before.trimmed.last == "(", after.trimmed.first == ")" {
            before = String(before.trimmed.dropLast())
            after = String(after.trimmed.dropFirst())
        }
        let isNote = after.trimmed.first.map { ",;:-(".contains($0) } ?? false
        let start = trimmed(before)
        let end = trimmed(after)
        let words = start == nil || !isNote ? [start, end].compactMap(\.self).joined(separator: " ") : start ?? ""
        guard !words.isEmpty else { return nil }
        return (words, make(number, only.unit, units, rest: nil), start != nil && isNote ? end : nil)
    }

    private static func trimmed(_ text: String) -> String? {
        var text = text.trimmed
        while let last = text.last, ",;:-=(".contains(last) || last.isWhitespace { text.removeLast() }
        while let first = text.first, ",;:-=)".contains(first) || first.isWhitespace { text.removeFirst() }
        return text.nilIfBlank
    }

    // MARK: Finding

    private struct Hit {
        let range: Range<String.Index>
        /// Nil if it cannot be read for sure.
        let number: Double?
        let unit: String
    }

    /// Every number that has a unit right after it.
    private static func find(in text: String, allowed: [String], locale: Locale) -> [Hit] {
        let pattern = /([0-9][0-9.,]*)\s*(%(?:\s*\(?\s*[wWvV]\s*\/\s*[vV]\s*\)?)?|[A-Za-z\u{00B5}\u{03BC}\u{00D7}][^\s,;()\[\]]*)/
        return text.matches(of: pattern).compactMap { match in
            // Such as the 5 in DH5a, or the 10 in 5-10.
            let before = match.range.lowerBound > text.startIndex ? text[text.index(before: match.range.lowerBound)] : " "
            let isCut = before.isLetter || before.isNumber || ".,-_/^+\u{2013}\u{2212}~<>\u{2264}\u{2265}\u{2248}\u{00B1}\u{00D7}".contains(before)
            // "about 5", or the end of "5 - 10" and "5 to 10".
            let isRange = text[..<match.range.lowerBound].contains(/(?:[~<>\u{2264}\u{2265}\u{2248}\u{00B1}]|\d\s*(?:-|\u{2013}|to))\s*$/)
            var word = String(match.2)
            var end = match.range.upperBound
            while let last = word.last, ".:".contains(last) {
                word.removeLast()
                end = text.index(before: end)
            }
            guard let unit = symbol(word, allowed: allowed) else { return nil }
            // "3 x 5 mL" is a count and a volume, not 3X.
            if unit == "X", text[end...].first(where: { !$0.isWhitespace })?.isNumber == true { return nil }
            // A letter in front makes it part of a name. Any other sign makes the amount unclear.
            if before.isLetter { return nil }
            return Hit(range: match.range.lowerBound..<end, number: isCut || isRange ? nil : number(String(match.1), locale: locale), unit: unit)
        }
    }

    // MARK: Numbers and units

    /// Nil for anything doubtful. "1,000" is a thousand to one person and one to another.
    static func number(_ text: String, locale: Locale = .autoupdatingCurrent) -> Double? {
        let text = text.trimmed
        let grouping = locale.groupingSeparator ?? ","
        let parts = text.components(separatedBy: grouping)
        if parts.count == 2, parts[1].count == 3, !text.contains(locale.decimalSeparator ?? ".") { return nil }
        return NumberEntry.read(text, locale: locale)
    }

    /// The symbol the app uses for a unit as somebody typed it, or "%" for one that does not say of
    /// what. Capitals count, because mM and MM differ.
    static func symbol(_ typed: String, allowed: [String]) -> String? {
        let text = typed.trimmed.replacing("\u{03BC}", with: "\u{00B5}")
        if text.hasPrefix("%") || text.hasSuffix("%") {
            let kind = text.lowercased().filter(\.isLetter)
            let symbol = ["": "%", "wv": LabelConcentration.Unit.percentWeightVolume.rawValue, "vv": LabelConcentration.Unit.percentVolumeVolume.rawValue][kind]
            return symbol.flatMap { $0 == "%" ? (allowed.contains { $0.hasPrefix("%") } ? $0 : nil) : allowed.contains($0) ? $0 : nil }
        }
        let pieces = text.components(separatedBy: "/").map(\.trimmed)
        let symbol = pieces.enumerated().map { index, piece in
            if index == 0, pieces.count == 2, ["u", "unit", "units"].contains(piece.lowercased()) { return "U" }
            if pieces.count == 1, ["x", "\u{00D7}"].contains(piece) { return "X" }
            return FileQuantity.spellings[piece] ?? piece
        }.joined(separator: "/")
        return allowed.contains(symbol) ? symbol : nil
    }
}
