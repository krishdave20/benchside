import Foundation

/// "What's 5 times 7" and "12 percent of 80". Worked out here and never by a language model.
enum Arithmetic {
    struct Sum: Equatable {
        /// As it was asked, with the numbers in digits.
        let question: String
        let answer: String
    }

    /// Nil unless the whole sentence is one sum. `text` has its numbers in digits.
    static func read(_ text: String) -> Sum? {
        let words = text.lowercased().replacing(#/\bone\b/#, with: "1").replacing(#/\s*%/#, with: " percent")
            .trimmingCharacters(in: CharacterSet(charactersIn: " ?.!="))
        let opening = #/^(?:(?:ok|okay|so|hey|erlen|and|quick)\s+)*(?:what's|whats|what is|how much is|how much's|calculate|work out)\s+/#
        let isAsked = words.contains(opening)
        let sum = words.replacing(opening, with: "")
        // The word after it is a unit, which the answer keeps: "12 percent of 80 mils".
        if let match = sum.wholeMatch(of: #/(half|a third|a quarter|0\.\d+|[\d.]+ percent) of ([\d.]+)( [a-z]+)?/#),
            let whole = Double(match.output.2)
        {
            let part: Double? = switch match.output.1 {
            case "half": 0.5
            case "a third": 1 / 3
            case "a quarter": 0.25
            // "Half" may have been put in digits already.
            case let part where !part.hasSuffix("percent"): Double(part)
            default: Double(match.output.1.split(separator: " ")[0]).map { $0 / 100 }
            }
            return part.map { Sum(question: sum.replacing(#/^0\.5 of/#, with: "half of"), answer: written($0 * whole) + (match.output.3 ?? "")) }
        }
        guard let match = sum.wholeMatch(of: #/([\d.]+) (plus|\+|minus|-|times|x|multiplied by|\*|divided by|over|\/) ([\d.]+)/#),
            let a = Double(match.output.1), let b = Double(match.output.3)
        else { return nil }
        let sign = String(match.output.2)
        // "1 over 100" and "10 x 5" can be something else at a bench, unless they were asked as a sum.
        guard isAsked || ["plus", "minus", "times", "multiplied by", "divided by"].contains(sign) else { return nil }
        let result: Double
        switch sign {
        case "plus", "+": result = a + b
        case "minus", "-": result = a - b
        case "times", "x", "multiplied by", "*": result = a * b
        default:
            guard b != 0 else { return nil }
            result = a / b
        }
        return Sum(question: sum, answer: written(result))
    }

    /// Six digits at most, and no more than there are.
    private static func written(_ value: Double) -> String {
        value.formatted(.number.precision(.significantDigits(1...6)).locale(Locale(identifier: "en_US")))
    }
}
