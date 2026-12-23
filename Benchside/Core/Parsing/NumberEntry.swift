import Foundation

/// Reads a number typed by hand. It refuses anything doubtful, because "1,5" read as 15 would
/// be a tenfold mistake.
enum NumberEntry {
    static func read(_ text: String, locale: Locale = .autoupdatingCurrent) -> Double? {
        let text = text.trimmingCharacters(in: .whitespaces).lowercased()
        let halves = text.split(separator: "e", omittingEmptySubsequences: false)
        guard let first = halves.first, halves.count <= 2, let number = plain(String(first), locale) else { return nil }
        guard halves.count == 2 else { return number }
        guard let power = Int(halves[1]), abs(power) <= 30 else { return nil }
        // Built from text, because 7 × pow(10, -3) picks up a rounding error.
        return Double("\(number)e\(power)") ?? number * pow(10, Double(power))
    }

    /// The other way round: text that `read` turns back into the same number. No thousands
    /// separators, and never "1E-05".
    static func text(_ number: Double, locale: Locale = .autoupdatingCurrent) -> String {
        number.formatted(.number.grouping(.never).precision(.significantDigits(1...15)).locale(locale))
    }

    static func count(_ text: String, locale: Locale = .autoupdatingCurrent) -> Int? {
        guard let number = read(text, locale: locale), number.rounded() == number, abs(number) < 1e15 else { return nil }
        return Int(number)
    }

    private static func plain(_ text: String, _ locale: Locale) -> Double? {
        let parts = text.components(separatedBy: locale.decimalSeparator ?? ".")
        guard parts.count <= 2, let whole = digits(grouped: parts[0], by: locale.groupingSeparator ?? ",") else { return nil }
        guard parts.count == 2 else { return whole.isEmpty ? nil : Double(whole) }
        guard let fraction = digits(parts[1]), !(whole + fraction).isEmpty else { return nil }
        return Double("\(whole.isEmpty ? "0" : whole).\(fraction.isEmpty ? "0" : fraction)")
    }

    /// Thousands separators only count when every group after the first has three digits.
    private static func digits(grouped text: String, by separator: String) -> String? {
        let groups = text.components(separatedBy: separator)
        guard groups.count > 1 else { return digits(text) }
        guard (1...3).contains(groups[0].count), groups.dropFirst().allSatisfy({ $0.count == 3 }) else { return nil }
        return digits(groups.joined())
    }

    /// Some keyboards type other digits than 0 to 9.
    private static func digits(_ text: String) -> String? {
        let values = text.map { $0.isNumber ? $0.wholeNumberValue : nil }
        guard !values.contains(where: { $0 == nil || $0 ?? 10 > 9 }) else { return nil }
        return values.compactMap { $0.map(String.init) }.joined()
    }
}
