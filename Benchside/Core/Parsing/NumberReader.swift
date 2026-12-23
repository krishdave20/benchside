struct NumberReading: Hashable, Sendable {
    var value: Double
    /// The token after the number.
    var end: Int
    /// "One fifty" for 150. It could also be two numbers, so the app reads it back.
    var isColloquial = false
}

/// Reads numbers written as digits, words or a mix, such as "1.5 million".
///
/// "To", "for" and "a" are never numbers, even though they sound like 2, 4 and 1.
enum NumberReader {
    private static let small = [
        "zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7,
        "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14,
        "fifteen": 15, "sixteen": 16, "seventeen": 17, "eighteen": 18, "nineteen": 19,
    ]
    private static let tens = [
        "twenty": 20, "thirty": 30, "forty": 40, "fourty": 40, "fifty": 50, "sixty": 60,
        "seventy": 70, "eighty": 80, "ninety": 90,
    ]
    private static let scales = ["hundred": 100.0, "thousand": 1e3, "k": 1e3, "million": 1e6]
    private static let ordinals = [
        "first": 1, "second": 2, "third": 3, "fourth": 4, "fifth": 5, "sixth": 6, "seventh": 7,
        "eighth": 8, "ninth": 9, "tenth": 10,
    ]

    static func isNumberWord(_ word: String) -> Bool {
        small[word] != nil || tens[word] != nil || scales[word] != nil && word != "k"
    }

    static func read(_ tokens: [Token], at start: Int) -> NumberReading? {
        guard start < tokens.count else { return nil }
        let word = tokens[start].word
        if ["minus", "negative", "−"].contains(word) {
            guard let positive = magnitude(tokens, at: start + 1) else { return nil }
            return NumberReading(
                value: -positive.value, end: positive.end, isColloquial: positive.isColloquial)
        }
        return magnitude(tokens, at: start).map { addingPower(to: $0, tokens) }
    }

    private static func magnitude(_ tokens: [Token], at start: Int) -> NumberReading? {
        func word(_ index: Int) -> String { index < tokens.count ? tokens[index].word : "" }
        guard start < tokens.count else { return nil }
        if word(start) == "half" {
            let hasArticle = ["a", "an"].contains(word(start + 1))
            return NumberReading(value: 0.5, end: start + (hasArticle ? 2 : 1))
        }
        var number: NumberReading
        if case .number(let value) = tokens[start].kind {
            number = NumberReading(value: value, end: start + 1)
            // "1 .2" is most likely 1.2, but "2 .5 mL tubes" is two numbers, so it is read back.
            // After a zero there is nothing else it could be.
            if start + 1 < tokens.count, value >= 0, tokens[start].text.allSatisfy(\.isNumber),
                case .number(let decimals) = tokens[start + 1].kind, tokens[start + 1].text.hasPrefix("."),
                !tokens[start + 1].followsBreak
            {
                number = NumberReading(value: value + decimals, end: start + 2, isColloquial: value != 0)
            }
        } else if ["a", "an"].contains(word(start)), let scale = scales[word(start + 1)], word(start + 1) != "k" {
            number = NumberReading(value: scale, end: start + 2)
        } else if word(start) == "point" {
            number = NumberReading(value: 0, end: start)
        } else if let spoken = underHundred(tokens, at: start) {
            number = spoken
        } else if let scale = scales[word(start)], word(start) != "k" {
            number = NumberReading(value: scale, end: start + 1)
        } else {
            return nil
        }

        if word(number.end) == "point", let decimals = decimals(tokens, at: number.end + 1) {
            number.value += decimals.value
            number.end = decimals.end
        } else if word(start) == "point" {
            return nil
        }
        number = addingScales(to: number, tokens, start: start)
        if word(number.end) == "and", word(number.end + 1) == "a", word(number.end + 2) == "half" {
            number.value += 0.5
            number.end += 3
        }
        return number
    }

    /// "Ninety-five", "fifteen" or "five".
    private static func underHundred(_ tokens: [Token], at index: Int) -> NumberReading? {
        guard index < tokens.count else { return nil }
        if let value = small[tokens[index].word] {
            return NumberReading(value: Double(value), end: index + 1)
        }
        guard let ten = tens[tokens[index].word] else { return nil }
        if index + 1 < tokens.count, !tokens[index + 1].followsBreak,
            let unit = small[tokens[index + 1].word], (1...9).contains(unit)
        {
            return NumberReading(value: Double(ten + unit), end: index + 2)
        }
        return NumberReading(value: Double(ten), end: index + 1)
    }

    /// Applies "hundred" and "thousand", and adds what follows them.
    private static func addingScales(to first: NumberReading, _ tokens: [Token], start: Int) -> NumberReading {
        func word(_ index: Int) -> String { index < tokens.count ? tokens[index].word : "" }
        var number = first
        // "One fifty" is 150. Digits never join up this way.
        if case .word = tokens[start].kind, (1...9).contains(number.value), number.end == start + 1,
            number.end < tokens.count, !tokens[number.end].followsBreak,
            let rest = underHundred(tokens, at: number.end), rest.value >= 10
        {
            return NumberReading(value: number.value * 100 + rest.value, end: rest.end, isColloquial: true)
        }
        var total = 0.0
        var lastScale = scales[word(number.end - 1)] ?? 0
        if lastScale == 1e3 || lastScale == 1e6 { (total, number.value) = (number.value, 0) }
        while true {
            if let scale = scales[word(number.end)] {
                number.value = (number.value == 0 ? 1 : number.value) * scale
                number.end += 1
                lastScale = scale
                if scale > 100 { (total, number.value) = (total + number.value, 0) }
                continue
            }
            guard lastScale > 0 else { break }
            let next = word(number.end) == "and" ? number.end + 1 : number.end
            guard next < tokens.count, !tokens[next].followsBreak, number.value.truncatingRemainder(dividingBy: 100) == 0,
                let rest = underHundred(tokens, at: next)
            else { break }
            number.value += rest.value
            number.end = rest.end
            lastScale = 0
        }
        number.value += total
        return number
    }

    /// "Oh five" after "point" is .05, and "twenty five" is .25.
    private static func decimals(_ tokens: [Token], at start: Int) -> NumberReading? {
        var digits = ""
        var index = start
        while index < tokens.count {
            if ["oh", "o"].contains(tokens[index].word) {
                digits += "0"
                index += 1
            } else if case .number(let value) = tokens[index].kind, digits.isEmpty, value >= 0 {
                digits = tokens[index].text
                index += 1
                break
            } else if let part = underHundred(tokens, at: index), part.value < 10 || digits.allSatisfy({ $0 == "0" }) {
                digits += "\(Int(part.value))"
                index = part.end
                if part.value >= 10 { break }
            } else {
                break
            }
        }
        return Double("0.\(digits)").flatMap { digits.isEmpty ? nil : NumberReading(value: $0, end: index) }
    }

    /// "10^5", "ten to the minus five" and "5 x 10^5".
    private static func addingPower(to number: NumberReading, _ tokens: [Token]) -> NumberReading {
        func word(_ index: Int) -> String { index < tokens.count ? tokens[index].word : "" }
        if number.value == 10, let power = exponent(tokens, at: number.end) {
            return NumberReading(value: powerOfTen(power.value), end: Int(power.end))
        }
        if ["x", "×", "times"].contains(word(number.end)),
            let ten = magnitude(tokens, at: number.end + 1), ten.value == 10,
            let power = exponent(tokens, at: ten.end)
        {
            return NumberReading(value: number.value * powerOfTen(power.value), end: power.end)
        }
        return number
    }

    private static func exponent(_ tokens: [Token], at start: Int) -> (value: Int, end: Int)? {
        func word(_ index: Int) -> String { index < tokens.count ? tokens[index].word : "" }
        var index = start
        if word(index) == "^" {
            index += 1
        } else if word(index) == "to", word(index + 1) == "the" {
            index += 2
        } else {
            return nil
        }
        let isNegative = ["minus", "negative", "−"].contains(word(index))
        if isNegative { index += 1 }
        let value = ordinals[word(index)].map { NumberReading(value: Double($0), end: index + 1) }
            ?? magnitude(tokens, at: index)
        guard let value, let power = Int(exactly: value.value), abs(power) <= 15 else { return nil }
        return (isNegative ? -power : power, value.end)
    }

    static func powerOfTen(_ power: Int) -> Double {
        let size = (0..<abs(power)).reduce(1.0) { total, _ in total * 10 }
        return power < 0 ? 1 / size : size
    }
}
