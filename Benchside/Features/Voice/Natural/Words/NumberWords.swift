/// Numbers as words. Takes digits as text, so a long serial number is no problem.
enum NumberWords {
    private static let small = [
        "zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen",
        "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen",
    ]
    private static let tens = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
    private static let scales = ["", "thousand", "million", "billion", "trillion"]
    private static let ordinals = [
        "one": "first", "two": "second", "three": "third", "five": "fifth", "eight": "eighth", "nine": "ninth", "twelve": "twelfth",
    ]

    static func isNumber(_ word: String) -> Bool { small.contains(word) || tens.dropFirst(2).contains(word) }

    static func each(_ digits: String) -> [String] { digits.compactMap(\.wholeNumberValue).map { small[$0] } }

    /// "250" is "two hundred fifty", and "two hundred and fifty" in British English.
    static func cardinal(_ digits: String, _ accent: SpokenAccent) -> [String] {
        let trimmed = String(digits.drop { $0 == "0" })
        guard digits.count == 1 || digits.first != "0", trimmed.count <= 15, let value = Int(digits) else { return each(digits) }
        guard value > 0 else { return [small[0]] }
        var words: [String] = []
        var rest = value
        for scale in scales.indices.reversed() {
            let unit = (0..<scale).reduce(1) { size, _ in size * 1000 }
            let part = rest / unit
            rest %= unit
            guard part > 0 else { continue }
            if accent == .british, scale == 0, part < 100, !words.isEmpty { words.append("and") }
            words += underThousand(part, accent) + (scale > 0 ? [scales[scale]] : [])
        }
        return words
    }

    private static func underThousand(_ value: Int, _ accent: SpokenAccent) -> [String] {
        var words = value >= 100 ? [small[value / 100], "hundred"] : []
        let rest = value % 100
        if rest > 0, !words.isEmpty, accent == .british { words.append("and") }
        if rest >= 20 {
            words.append(tens[rest / 10])
            if rest % 10 > 0 { words.append(small[rest % 10]) }
        } else if rest > 0 {
            words.append(small[rest])
        }
        return words
    }

    static func ordinal(_ digits: String, _ accent: SpokenAccent) -> [String] {
        var words = cardinal(digits, accent)
        guard let last = words.popLast() else { return [] }
        if let ordinal = ordinals[last] { return words + [ordinal] }
        return words + [last.hasSuffix("y") ? last.dropLast() + "ieth" : last + "th"]
    }

    /// The way numbers in names are read: "293" is "two ninety three", "1655" is "sixteen fifty five".
    static func code(_ digits: String, _ accent: SpokenAccent) -> [String] {
        guard digits.first != "0" || digits.count == 1, digits.count <= 4, let value = Int(digits) else { return each(digits) }
        if digits.count < 3 || value % 1000 == 0 || (digits.count == 3 && value % 100 == 0) { return cardinal(digits, accent) }
        let head = cardinal(String(value / 100), accent)
        let tail = value % 100
        if tail == 0 { return head + ["hundred"] }
        return head + (tail < 10 ? ["oh"] : []) + cardinal(String(tail), accent)
    }

    /// "1985" is "nineteen eighty five" and "2026" is "twenty twenty six".
    static func year(_ digits: String, _ accent: SpokenAccent) -> [String] {
        guard let value = Int(digits), !(2000..<2010).contains(value) else { return cardinal(digits, accent) }
        return code(digits, accent)
    }

    /// "9:30" is "nine thirty", "9:05" is "nine oh five" and "9:00" is "nine o'clock".
    static func time(_ hours: String, _ minutes: String, isPlain: Bool, _ accent: SpokenAccent) -> [String] {
        let hour = cardinal(String(Int(hours) ?? 0), accent)
        guard let minute = Int(minutes), minute > 0 else { return hour + (isPlain ? ["o'clock"] : []) }
        return hour + (minute < 10 ? ["oh"] : []) + cardinal(String(minute), accent)
    }

    static func decimal(_ whole: String, _ part: String, _ accent: SpokenAccent) -> [String] {
        (whole.isEmpty ? [] : cardinal(whole, accent)) + ["point"] + each(part)
    }

    /// "1/2" and "3/4". Nil for one that has no name, such as "7/13".
    static func fraction(_ top: String, _ bottom: String, _ accent: SpokenAccent) -> [String]? {
        guard let above = Int(top), let below = Int(bottom), above > 0, above < below else { return nil }
        let names = [2: "half", 3: "third", 4: "quarter", 5: "fifth", 8: "eighth", 10: "tenth"]
        return names[below].map { cardinal(top, accent) + [above > 1 ? $0 + "s" : $0] }
    }
}
