import Foundation

/// What fits on a cap.
enum CapName {
    /// The first word, and the last one below it, because "A" or "14" is often all that tells two apart.
    static func lines(_ name: String) -> [String] {
        let words = name.split(whereSeparator: \.isWhitespace)
        guard let first = words.first else { return [] }
        guard words.count > 1, let last = words.last else { return [String(first.prefix(7))] }
        return [String(first.prefix(7)), String(last.suffix(6))]
    }

    /// Three letters for a box shown whole. "Sample 14" is S14 there, and "Kanamycin" is Kan.
    static func tiny(_ name: String) -> String {
        let words = name.split(whereSeparator: \.isWhitespace)
        guard words.count > 1, let first = words.first, let last = words.last,
            last.count < 3 || last.contains(where: \.isNumber)
        else { return String(words.first?.prefix(3) ?? "") }
        return "\(first.prefix(1))\(last.suffix(2))"
    }

    /// The same name always gets the same color, also after a restart. `hashValue` would not.
    static func color(_ name: String, of count: Int) -> Int {
        let sum = name.lowercased().unicodeScalars.reduce(UInt64(5381)) { ($0 &* 33) ^ UInt64($1.value) }
        return Int(sum % UInt64(max(count, 1)))
    }
}
