import Foundation

/// What stands before the text of a line in a list: "1.", "Step 3:", "1.2", "a)", "ii." or a bullet.
struct ListMarker: Hashable {
    enum Kind: Hashable {
        case number(Int)
        /// "1.2" is [1, 2].
        case path([Int])
        /// `series` is the way it is written, so "a." and "(a)" are two lists.
        case letter(series: String, position: Int)
        case bullet(Character)
    }

    var kind: Kind
    var text: String

    /// Takes a number or a bullet off a line. "1.5 mL" and "1: 10" are not markers.
    init?(_ line: String) {
        if let match = line.firstMatch(of: /^(?:[Ss]tep\s+(\d{1,3})[.):]|(\d{1,3})[.)])\s+/) {
            guard let number = (match.1 ?? match.2).flatMap({ Int($0) }) else { return nil }
            self.init(kind: .number(number), text: String(line[match.range.upperBound...]).trimmed)
        } else if let match = line.firstMatch(of: /^([-*+•◦▪‣·])\s+(?:\[[ xX]?\]\s+)?/), let bullet = match.1.first {
            self.init(kind: .bullet(bullet), text: String(line[match.range.upperBound...]).trimmed)
        } else {
            return nil
        }
    }

    init(kind: Kind, text: String) {
        self.kind = kind
        self.text = text
    }

    /// "1.2 Mix", if it comes right after `last`. "1.5 mL" is an amount.
    static func path(_ line: String, after last: [Int]) -> ListMarker? {
        guard let match = line.firstMatch(of: /^(\d{1,2}(?:\.\d{1,2})+)[.)]?\s+/) else { return nil }
        let path = match.1.split(separator: ".").compactMap { Int($0) }
        let rest = String(line[match.range.upperBound...]).trimmed
        let isUnit = rest.contains(
            /^(?:[µμumnkpf]?(?:[Ll]|g|M|m|mol)|[Uuhsdx×X]|hrs?|hours?|min\w*|sec\w*|days?|vol\w*|fold|kb|bp|rpm|times|parts?|cm|mm)\b|^[%°×]/)
        guard !isUnit, let end = path.last else { return nil }
        var expected = [last + [1]]
        if last.count >= path.count { expected.append(Array(last.prefix(path.count - 1)) + [last[path.count - 1] + 1]) }
        // "2.1" after "1.3", with no line for 2 itself.
        if end == 1, let first = path.first, path.count == 2, first == (last.first ?? 0) + 1 { return ListMarker(kind: .path(path), text: rest) }
        return expected.contains(path) ? ListMarker(kind: .path(path), text: rest) : nil
    }

    /// Every way to read a letter at the start of a line. "i." is the ninth letter or the first
    /// Roman number, and only the lines around it can tell.
    static func letters(_ line: String) -> [ListMarker] {
        guard let match = line.firstMatch(of: /^(\(?)([a-z]|[A-Z]|[ivx]{2,5})([.)])\s+/) else { return [] }
        let text = String(line[match.range.upperBound...]).trimmed
        let word = String(match.2)
        let isSmall = word.first?.isLowercase == true
        var found: [ListMarker] = []
        if let scalar = word.unicodeScalars.first, word.count == 1 {
            let position = Int(scalar.value) - (isSmall ? 96 : 64)
            found.append(ListMarker(kind: .letter(series: "\(match.1)\(isSmall ? "a" : "A")\(match.3)", position: position), text: text))
        }
        if let position = roman.firstIndex(of: word) {
            found.append(ListMarker(kind: .letter(series: "\(match.1)i\(match.3)", position: position + 1), text: text))
        }
        return found
    }

    static let roman = [
        "i", "ii", "iii", "iv", "v", "vi", "vii", "viii", "ix", "x", "xi", "xii", "xiii", "xiv", "xv", "xvi",
    ]
}
