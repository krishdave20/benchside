import Foundation

/// Reads the numbers in one sentence that can be used as they are.
struct StepAmounts {
    let text: String

    /// The only amount of this kind in the sentence. Nil if there are more, or if it is a range, a list, an
    /// example or doubtful in any way.
    func only<Q: Quantity>(_: Q.Type) -> Q? {
        let all = amounts(Q.self)
        return all.count == 1 ? all[0].value : nil
    }

    /// The amount right after some words, such as "to" or "final concentration of". The pattern ends in `$`.
    func amount<Q: Quantity>(_: Q.Type, after words: Regex<Substring>) -> Q? {
        let found = amounts(Q.self, onlyClear: false).filter { text[..<$0.range.lowerBound].contains(words.ignoresCase()) }
        return found.count == 1 && found[0].isClear ? found[0].value : nil
    }

    func has<Q: Quantity>(_: Q.Type) -> Bool { !amounts(Q.self, onlyClear: false).isEmpty }

    struct Amount<Q> {
        let value: Q
        let range: Range<String.Index>
        let isClear: Bool
    }

    /// With `onlyClear`, an unclear one makes the whole list empty: "10 mL or 15 to 20 mL" has no one answer.
    func amounts<Q: Quantity>(_: Q.Type, onlyClear: Bool = true) -> [Amount<Q>] {
        // "5 × 10⁵" and "5 × g" are not five times as strong.
        let pattern = /(?<n>\d+(?:[.,]\d+)*)\s*-?(?<u>%|[A-Za-zµμ]+(?:\/[A-Za-zµμ]+)?|×(?!\s*(?:\d|g\b)))(?![A-Za-z0-9\/⁰-⁹])/
        let found = text.matches(of: pattern).compactMap { match -> Amount<Q>? in
            let symbol = match.u.replacingOccurrences(of: "μ", with: "µ").replacingOccurrences(of: "uL", with: "µL")
                .replacingOccurrences(of: "uM", with: "µM").replacingOccurrences(of: "ug", with: "µg").replacingOccurrences(of: "×", with: "X")
            // A bare "%" fits both kinds. The caller asks for the kind that the words around it make clear.
            let named = Q.Unit(rawValue: symbol) ?? (symbol == "%" ? Q.Unit.allCases.first { $0.rawValue.hasPrefix("%") } : nil)
            guard let unit = named else { return nil }
            let number = StepReader.Number(match.n)
            guard let first = number.readings.first, first > 0 else { return nil }
            return Amount(value: Q(first, unit), range: match.range, isClear: number.isClear && Self.isAlone(match.range, in: text))
        }
        return onlyClear && !found.allSatisfy(\.isClear) ? [] : found
    }

    /// Not part of a range or a list, and not an example.
    static func isAlone(_ range: Range<String.Index>, in text: String) -> Bool {
        let before = text[..<range.lowerBound]
        let after = text[range.upperBound...]
        if before.last.map({ $0.isLetter || $0.isNumber }) == true { return false }
        // "0.7 to 1%", "1 or 2%", "1, 2 and 4 µM", "5 ± 1", "1/2" and "< 5".
        if before.contains(/(?:\d\S*\s*(?:-|−|–|—|±|to|or|and|,)|\+\/-|[\/.,<>≤≥]|\d)\s*$/.ignoresCase()) { return false }
        if before.contains(/\b(?:between|under|over|above|below|than|least|most|up\s+to|within)\s*(?:about\s*)?$/.ignoresCase()) { return false }
        if after.contains(/^\s*(?:-|−|–|—|±|to|or)\s*[\d.]/.ignoresCase()) { return false }
        return !before.contains(/\b(?:example|e\.g|such\s+as|commonly|usually|often|typically|say)\b/.ignoresCase())
    }
}
