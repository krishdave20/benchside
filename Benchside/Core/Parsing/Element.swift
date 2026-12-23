/// A piece of a sentence with its meaning attached, such as "ten mils".
struct Element: Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        case word
        /// A number with no unit.
        case number(Double)
        case ratio(Double, Double)
        case count(Double, CountNoun)
        case duration(TimeSpan, lastUnit: TimeSpan.Unit)
        case measurement(Measurement)
    }

    let kind: Kind
    /// Positions in the token list.
    let tokens: Range<Int>
    /// As it was said, in lower case.
    let text: String
    /// Set for a number such as "one fifty".
    let colloquial: Double?

    var isWord: Bool { kind == .word }
    var number: Double? { if case .number(let value) = kind { value } else { nil } }
    var duration: TimeSpan? { if case .duration(let span, _) = kind { span } else { nil } }
    var measurement: Measurement? { if case .measurement(let value) = kind { value } else { nil } }
}

/// A number with a unit. There are several candidates when the unit has several meanings.
struct Measurement: Hashable, Sendable {
    let number: Double
    let candidates: [RecordedValue]
    /// The unit as it was said.
    let unit: String
    /// The unit that was probably meant, if this looks like a mishearing.
    let meant: String?
}

/// Splits a transcript into elements.
struct Scanner: Sendable {
    let units: UnitReader

    /// What "x amp" turns into after a number: "hundred x amp" comes back as "hundred exam".
    static let runTogether: Set = ["exam", "exempt", "xm"]

    func elements(_ tokens: [Token]) -> [Element] {
        var elements: [Element] = []
        var index = 0
        while index < tokens.count {
            let (kind, end, colloquial) = next(tokens, at: index)
            let text = tokens[index..<end].map(\.word).joined(separator: " ")
            elements.append(Element(kind: kind, tokens: index..<end, text: text, colloquial: colloquial))
            index = end
        }
        return elements
    }

    private func next(_ tokens: [Token], at index: Int) -> (Element.Kind, end: Int, colloquial: Double?) {
        if case .ratio(let a, let b) = tokens[index].kind { return (.ratio(a, b), index + 1, nil) }
        if let (span, unit, end) = duration(tokens, at: index) {
            return (.duration(span, lastUnit: unit), end, nil)
        }
        if let (kind, end) = opticalDensity(tokens, at: index) { return (kind, end, nil) }
        guard let number = NumberReader.read(tokens, at: index) ?? singular(tokens, at: index) else {
            return (.word, index + 1, nil)
        }
        let colloquial = number.isColloquial ? number.value : nil
        if let (measurement, end) = measurement(number, tokens) {
            return (.measurement(measurement), end, colloquial)
        }
        if number.end < tokens.count, Self.runTogether.contains(tokens[number.end].word) {
            let fold = UnitMeaning.fold.value(number.value)
            let strength = Measurement(number: number.value, candidates: [fold], unit: "X", meant: nil)
            return (.measurement(strength), number.end, colloquial)
        }
        if number.end < tokens.count, let noun = UnitReader.count(tokens[number.end]) {
            return (.count(number.value, noun), number.end + 1, colloquial)
        }
        return (.number(number.value), number.end, colloquial)
    }

    /// "A liter of 5 M NaCl" means one liter.
    private func singular(_ tokens: [Token], at index: Int) -> NumberReading? {
        let nouns = ["liter", "litre", "milliliter", "millilitre", "mil", "microliter", "microlitre"]
        guard ["a", "an"].contains(tokens[index].word), index + 1 < tokens.count,
            nouns.contains(tokens[index + 1].word)
        else { return nil }
        return NumberReading(value: 1, end: index + 1)
    }

    func measurement(_ number: NumberReading, _ tokens: [Token]) -> (Measurement, end: Int)? {
        guard let unit = units.read(tokens, at: number.end) else { return nil }
        var candidates = unit.meanings.map { $0.value(number.value) }
        var end = unit.end
        if end < tokens.count, ["/", "per"].contains(tokens[end].word),
            let other = units.read(tokens, at: end + 1)
        {
            let combined = unit.meanings.flatMap { a in other.meanings.compactMap { a.value(number.value, per: $0) } }
            if !combined.isEmpty { (candidates, end) = (combined, other.end) }
        }
        let spoken = tokens[number.end..<end].map(\.text).joined(separator: " ")
        return (
            Measurement(number: number.value, candidates: candidates, unit: spoken, meant: unit.meant), end
        )
    }

    /// "OD 0.4" and "OD600 of 2.5", where the unit comes first.
    private func opticalDensity(_ tokens: [Token], at index: Int) -> (Element.Kind, end: Int)? {
        guard let unit = units.read(tokens, at: index), unit.meanings == [.od600] else { return nil }
        var next = unit.end
        if next < tokens.count, ["of", "at", "is"].contains(tokens[next].word) { next += 1 }
        guard let number = NumberReader.read(tokens, at: next) else { return nil }
        // "OD 0.4 mL" would be two different things, so leave it alone.
        guard units.read(tokens, at: number.end) == nil else { return nil }
        let value = OpticalDensity(number.value, .od600).recorded
        let measurement = Measurement(number: number.value, candidates: [value], unit: "OD", meant: nil)
        return (.measurement(measurement), number.end)
    }

    /// "Ten minutes", "an hour and a half", "1 h 30 min" and "one minute thirty".
    func duration(_ tokens: [Token], at start: Int) -> (TimeSpan, TimeSpan.Unit, end: Int)? {
        func word(_ index: Int) -> String { index < tokens.count ? tokens[index].word : "" }
        func unit(_ index: Int) -> TimeSpan.Unit? {
            index < tokens.count ? UnitReader.time(tokens[index]) : nil
        }
        var number = NumberReader.read(tokens, at: start)
        // "A second" is usually an ordinal, as in "a second digest".
        if number == nil, ["a", "an"].contains(word(start)), word(start + 1) != "second" {
            number = NumberReading(value: 1, end: start + 1)
        }
        // "Two ten minute timers" is not one timer of 210 minutes.
        guard let number, !number.isColloquial, let first = unit(number.end) else { return nil }
        var total = TimeSpan(number.value, first)
        var last = first
        var end = number.end + 1
        while true {
            let next = word(end) == "and" ? end + 1 : end
            if next > end, word(next) == "a", word(next + 1) == "half" {
                total = total + TimeSpan(0.5, last)
                end = next + 2
                continue
            }
            guard let more = NumberReader.read(tokens, at: next) else { break }
            if let smaller = unit(more.end), smaller.scale < last.scale {
                total = total + TimeSpan(more.value, smaller)
                last = smaller
                end = more.end + 1
                continue
            }
            // A bare number only counts if nothing after it claims it.
            let isClaimed = units.read(tokens, at: more.end) != nil || word(more.end) == "for"
                && NumberReader.read(tokens, at: more.end + 1) != nil
                || more.end < tokens.count && UnitReader.count(tokens[more.end]) != nil
            if next == end, !tokens[next].followsBreak, !isClaimed, more.value > 0, more.value < 60,
                let smaller: TimeSpan.Unit = [.hours: .minutes, .minutes: .seconds][last]
            {
                total = total + TimeSpan(more.value, smaller)
                last = smaller
                end = more.end
            }
            break
        }
        return (total, last, end)
    }
}
