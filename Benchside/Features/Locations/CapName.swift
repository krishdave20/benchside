import Foundation

/// What fits on a cap.
enum CapName {
    /// Up to about seven letters. A number at the end stays, because it is often all that tells two apart.
    static func short(_ name: String) -> String {
        let name = name.trimmingCharacters(in: .whitespaces)
        guard name.count > 7 else { return name }
        let words = name.split(separator: " ")
        guard let first = words.first, let last = words.last, words.count > 1, last.contains(where: \.isNumber) else {
            return String(name.prefix(6)).trimmingCharacters(in: .whitespaces)
        }
        return "\(first.prefix(3)) \(last.suffix(4))"
    }

    /// The same name always gets the same color, also after a restart. `hashValue` would not.
    static func color(_ name: String, of count: Int) -> Int {
        let sum = name.lowercased().unicodeScalars.reduce(UInt64(5381)) { ($0 &* 33) ^ UInt64($1.value) }
        return Int(sum % UInt64(max(count, 1)))
    }
}
