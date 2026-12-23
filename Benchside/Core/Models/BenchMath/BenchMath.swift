import Foundation

/// A line such as "3 x 1.5 mL + 10%", worked out with its units.
///
/// × and ÷ go before + and −, and equals go from left to right. A percent after + or − is a share of
/// everything before it, as on a pocket calculator. The reading shows all of that with parentheses.
enum BenchMath {
    enum Problem: Error, Hashable {
        /// Nothing typed yet, or it stops halfway, as in "3 x".
        case incomplete
        case badNumber(String)
        case unknownUnit(String)
        /// Something that is not part of a sum, or is in the wrong place.
        case unexpected(String)
        /// Two that cannot be added, as they were typed. "1.5 mL" and "10 mg".
        case differentKinds(String, String)
        /// A percent of nothing, as in "10% + 1 mL".
        case percentOfNothing
        case noSuchUnit
        case dividedByZero
        /// Less than nothing, in something that is measured.
        case belowZero
        case tooLarge
    }

    struct Answer: Hashable, Sendable {
        let value: RecordedValue
        /// The line with every step in parentheses.
        let reading: String
        /// True if a percent was taken of everything before it.
        let hasShare: Bool
    }

    static func solve(_ line: String, locale: Locale = .autoupdatingCurrent) throws -> Answer {
        var parser = MathParser(tokens: try MathToken.read(line, locale: locale))
        let result = try parser.whole()
        guard result.measure.value.isFinite else { throw Problem.tooLarge }
        guard let value = result.measure.recorded else { throw Problem.noSuchUnit }
        guard result.measure.dimensions == .none || result.measure.value >= 0 else { throw Problem.belowZero }
        return Answer(value: value, reading: result.text, hasShare: parser.hasShare)
    }

    static func record(_ line: String, _ answer: Answer) -> CalculationRecord {
        CalculationRecord(
            kind: .benchMath, inputs: [RecordedItem(.typedLine, .text(line.trimmed))], formula: answer.reading,
            results: [RecordedItem(.answer, answer.value)], warnings: [])
    }
}

/// One piece of the line.
enum MathToken: Hashable, Sendable {
    case number(Double, text: String, unit: MathUnit?)
    case percent(Double, text: String)
    case plus, minus, times, over, open, close

    var text: String {
        switch self {
        case .number(_, let text, let unit): unit.map { "\(text) \($0.symbol)" } ?? text
        case .percent(_, let text): text + "%"
        case .plus: "+"
        case .minus: "−"
        case .times: "×"
        case .over: "÷"
        case .open: "("
        case .close: ")"
        }
    }

    private static let signs: [Character: MathToken] = [
        "+": .plus, "-": .minus, "−": .minus, "–": .minus, "x": .times, "X": .times, "×": .times, "*": .times, "·": .times,
        "/": .over, "÷": .over, "(": .open, ")": .close,
    ]

    static func read(_ line: String, locale: Locale) throws -> [MathToken] {
        let letters = Array(line)
        var tokens: [MathToken] = []
        var index = 0
        func skipSpaces() { while index < letters.count, letters[index].isWhitespace { index += 1 } }
        while true {
            skipSpaces()
            guard index < letters.count else { return tokens }
            let letter = letters[index]
            if isDigit(letter) || isSeparator(letter, locale) {
                let (number, text) = try number(letters, &index, locale)
                skipSpaces()
                if index < letters.count, letters[index] == "%" {
                    index += 1
                    tokens.append(.percent(number, text: text))
                } else {
                    tokens.append(.number(number, text: text, unit: try unit(letters, &index)))
                }
            } else if let sign = signs[letter] {
                index += 1
                tokens.append(sign)
            } else {
                let word = word(letters, from: index)
                index += word.count
                guard word.lowercased() == "of" else { throw BenchMath.Problem.unexpected(word) }
                tokens.append(.times)
            }
        }
    }

    /// Not the small 2 in cm², which also counts as a number.
    private static func isDigit(_ letter: Character) -> Bool {
        letter.unicodeScalars.count == 1 && letter.unicodeScalars.first?.properties.numericType == .decimal
    }

    private static func isSeparator(_ letter: Character, _ locale: Locale) -> Bool {
        [locale.decimalSeparator ?? ".", locale.groupingSeparator ?? ","].contains(String(letter)) || ".,".contains(letter)
    }

    /// Goes through the same strict reader as the forms, so "1,5" is never taken for 15.
    private static func number(_ letters: [Character], _ index: inout Int, _ locale: Locale) throws -> (Double, String) {
        let start = index
        while index < letters.count, isDigit(letters[index]) || isSeparator(letters[index], locale) { index += 1 }
        // "2e-3", but not the start of a word.
        if index < letters.count, "eE".contains(letters[index]) {
            var end = index + 1
            if end < letters.count, "+-−".contains(letters[end]) { end += 1 }
            let digits = end
            while end < letters.count, isDigit(letters[end]) { end += 1 }
            if end > digits { index = end }
        }
        let text = String(letters[start..<index])
        guard let number = NumberEntry.read(text.replacingOccurrences(of: "−", with: "-"), locale: locale) else { throw BenchMath.Problem.badNumber(text) }
        return (number, text)
    }

    private static func isUnitLetter(_ letter: Character) -> Bool { letter.isLetter || letter == "µ" || letter == "\u{03BC}" }

    private static func word(_ letters: [Character], from start: Int) -> String {
        let end = letters[start...].firstIndex { !isUnitLetter($0) } ?? letters.count
        return String(letters[start..<max(end, start + 1)])
    }

    /// The unit after a number, or nil if the next thing is a sign. "mg/mL" is one unit, and "mg/10 mL"
    /// is a mass and then a division.
    private static func unit(_ letters: [Character], _ index: inout Int) throws -> MathUnit? {
        guard index < letters.count, isUnitLetter(letters[index]) else { return nil }
        let first = word(letters, from: index)
        if first.lowercased() == "of" { return nil }
        // "3x1.5" and "3 x (2 + 1)". No unit starts with x.
        if "xX".contains(letters[index]) { return nil }
        let slash = index + first.count
        if slash + 1 < letters.count, letters[slash] == "/", isUnitLetter(letters[slash + 1]) {
            let both = first + "/" + word(letters, from: slash + 1)
            guard let unit = MathUnit.named(both) else { throw BenchMath.Problem.unknownUnit(both) }
            index += both.count
            return unit
        }
        // "2mLx3" has its sign stuck to the unit.
        if let unit = MathUnit.named(first) {
            index += first.count
            return unit
        }
        if first.count > 1, let last = first.last, "xX".contains(last), let unit = MathUnit.named(String(first.dropLast())) {
            index += first.count - 1
            return unit
        }
        throw BenchMath.Problem.unknownUnit(first)
    }
}

private struct MathParser {
    /// A part that is worked out, with the way it reads.
    struct Part {
        var measure: Measure
        var text: String
        /// More than one number, so it needs parentheses inside something else.
        var isSum = false
        var isPercent = false

        var inside: String { isSum ? "(\(text))" : text }
    }

    let tokens: [MathToken]
    private var index = 0
    private(set) var hasShare = false
    private var depth = 0

    init(tokens: [MathToken]) { self.tokens = tokens }

    private var next: MathToken? { index < tokens.count ? tokens[index] : nil }

    mutating func whole() throws -> Part {
        let part = try sum()
        if let next { throw BenchMath.Problem.unexpected(next.text) }
        guard !part.isPercent else { throw BenchMath.Problem.percentOfNothing }
        return part
    }

    private mutating func sum() throws -> Part {
        var left = try product()
        while let sign = next, sign == .plus || sign == .minus {
            index += 1
            let right = try product()
            guard !left.isPercent else { throw BenchMath.Problem.percentOfNothing }
            let direction: Double = sign == .plus ? 1 : -1
            if right.isPercent {
                hasShare = true
                left.measure.value *= 1 + direction * right.measure.value
                left.text = "\(left.inside) × (1 \(sign.text) \(right.text))"
            } else {
                guard left.measure.dimensions == right.measure.dimensions else {
                    throw BenchMath.Problem.differentKinds(left.text, right.text)
                }
                let larger = max(abs(left.measure.value), abs(right.measure.value))
                left.measure.value += direction * right.measure.value
                // 0.3 - 0.1 - 0.2 is nothing, and not a tiny bit less.
                if abs(left.measure.value) < larger * 1e-12 { left.measure.value = 0 }
                left.text = "\(left.inside) \(sign.text) \(right.inside)"
            }
            left.isSum = true
        }
        return left
    }

    private mutating func product() throws -> Part {
        var left = try single()
        while let sign = next, sign == .times || sign == .over {
            index += 1
            let right = try single()
            if sign == .times {
                left.measure.value *= right.measure.value
                left.measure.dimensions = left.measure.dimensions + right.measure.dimensions
            } else {
                guard right.measure.value != 0 else { throw BenchMath.Problem.dividedByZero }
                left.measure.value /= right.measure.value
                left.measure.dimensions = left.measure.dimensions + -right.measure.dimensions
            }
            left.text = "\(left.inside) \(sign.text) \(right.inside)"
            left.isSum = true
            // "10% of 50 mL" is an amount, and no longer a percent.
            left.isPercent = false
        }
        return left
    }

    private mutating func single() throws -> Part {
        guard let token = next else { throw BenchMath.Problem.incomplete }
        index += 1
        switch token {
        case .number(let number, _, let unit):
            return Part(
                measure: Measure(value: number * (unit?.scale ?? 1), dimensions: unit?.dimensions ?? .none), text: token.text)
        case .percent(let number, _):
            return Part(measure: Measure(value: number / 100), text: token.text, isPercent: true)
        case .open:
            depth += 1
            // This calls itself, and a line full of parentheses must not crash the app. Ten deep is plenty.
            guard depth <= 10 else { throw BenchMath.Problem.unexpected("(") }
            var inside = try sum()
            guard let end = next else { throw BenchMath.Problem.incomplete }
            guard end == .close else { throw BenchMath.Problem.unexpected(end.text) }
            index += 1
            depth -= 1
            inside.isPercent = inside.isPercent && !inside.isSum
            return inside
        case .plus, .minus, .times, .over, .close: throw BenchMath.Problem.unexpected(token.text)
        }
    }
}
