// Numbers, and what they mean from the symbols around them.

extension LabReader {
    private static let months: [String] = [
        "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December",
    ]
    private static let dilutionWords: Set = ["dilution", "dilutions", "ratio", "mix", "split", "dilute", "diluted", "in", "serial"]
    private static let timeWords: Set = ["at", "until", "till", "by", "before", "after", "from", "around", "since", "about", "for"]

    /// `place` is at the number.
    mutating func readNumber(_ whole: String, _ part: String?, isRangeEnd: Bool = false) {
        let start = place
        if part == nil, !isRangeEnd, readDate(whole) || readClock(whole) || readFraction(whole) || readCode(whole) { return }
        place += 1
        say(part.map { NumberWords.decimal(whole, $0, accent) } ?? plain(whole, at: start))
        if readPower(isAfterTen: whole.hasSuffix("10")) || readEnding(whole, part) { return }
        readUnits(isOne: whole == "1" && part == nil)
        readRange(from: Double("\(whole).\(part ?? "0")"))
    }

    private func plain(_ whole: String, at index: Int) -> [String] {
        isYear(whole, at: index) ? NumberWords.year(whole, accent) : NumberWords.cardinal(whole, accent)
    }

    /// "December 2026", "December 23, 2026" and "in 2026."
    private func isYear(_ whole: String, at index: Int) -> Bool {
        guard whole.count == 4, piece(index)?.text == whole, let value = Int(whole), (1900..<2100).contains(value) else { return false }
        func isMonth(_ index: Int) -> Bool {
            guard let text = piece(index)?.text, text.count >= 3 else { return false }
            return Self.months.contains { $0.hasPrefix(text) }
        }
        if isMonth(index - 1) || digits(piece(index - 1)) != nil && isMonth(index - 2) { return true }
        if piece(index - 1)?.text == ",", digits(piece(index - 2)) != nil, isMonth(index - 3) { return true }
        let isLast = piece(index + 1).map { $0.kind == .symbol && !$0.isSpaced } ?? true
        return isLast && ["in", "since"].contains(piece(index - 1)?.text.lowercased())
    }

    // MARK: Dates, times and ratios

    /// "2026-12-23"
    private mutating func readDate(_ year: String) -> Bool {
        guard year.count == 4, touching(place + 1)?.text == "-", let month = digits(touching(place + 2)), month.count == 2,
            touching(place + 3)?.text == "-", let day = digits(touching(place + 4)), day.count == 2, isEnd(place + 5),
            let number = Int(month), (1...12).contains(number), let date = Int(day), (1...31).contains(date)
        else { return false }
        say(Self.months[number - 1])
        say(NumberWords.ordinal(String(date), accent))
        mark(",")
        say(NumberWords.year(year, accent))
        place += 5
        return true
    }

    /// "9:30" is a time and "1:10" is a ratio, unless the words around them say otherwise.
    private mutating func readClock(_ first: String) -> Bool {
        guard touching(place + 1)?.text == ":", let second = digits(touching(place + 2)) else { return false }
        let third = touching(place + 3)?.text == ":" ? digits(touching(place + 4)) : nil
        let end = place + (third == nil ? 3 : 5)
        let after = piece(end)?.text.lowercased() ?? ""
        let before = piece(place - 1)?.text.lowercased() ?? ""
        let hasDayHalf = ["am", "pm", "a", "p"].contains(after)
        let fits = second.count == 2 && first.count <= 2 && (Int(second) ?? 60) < 60 && (Int(first) ?? 24) < 24
        let isRatio = Self.dilutionWords.contains(after) || Self.dilutionWords.contains(before)
            || first == "1" && !hasDayHalf && !Self.timeWords.contains(before)
        if fits, third == nil, !isRatio {
            say(NumberWords.time(first, second, isPlain: !hasDayHalf, accent))
        } else if fits, let third, third.count == 2 {
            // A stopwatch: hours, minutes and seconds.
            let parts = [(first, "hour"), (second, "minute"), (third, "second")]
            for (digits, name) in parts where Int(digits) != 0 {
                let number = String(Int(digits) ?? 0)
                say(NumberWords.cardinal(number, accent) + [number == "1" ? name : name + "s"])
            }
        } else {
            say(NumberWords.cardinal(first, accent) + ["to"] + NumberWords.cardinal(second, accent))
            if let third { say(["to"] + NumberWords.cardinal(third, accent)) }
        }
        place = end
        readDayHalf()
        return true
    }

    private mutating func readDayHalf() {
        guard let text = piece(place)?.text.uppercased(), isLetters(piece(place)) else { return }
        if text == "AM" || text == "PM" {
            place += 1
        } else if text == "A" || text == "P", touching(place + 1)?.text == ".", touching(place + 2)?.text.uppercased() == "M" {
            place += touching(place + 3)?.text == "." && piece(place + 4) != nil ? 4 : 3
        } else {
            return
        }
        items.append(SpokenItem(kind: .letters(text.prefix(1) + "M", isPlural: false)))
    }

    /// "1/2" is "one half" and "260/280" is "two sixty over two eighty".
    private mutating func readFraction(_ top: String) -> Bool {
        guard touching(place + 1)?.text == "/", let bottom = digits(touching(place + 2)), touching(place + 3)?.text != "/" else {
            return false
        }
        if let words = NumberWords.fraction(top, bottom, accent) {
            say(words)
        } else {
            let isWavelengths = top.count == 3 && bottom.count == 3
            func words(_ digits: String) -> [String] {
                isWavelengths ? NumberWords.code(digits, accent) : NumberWords.cardinal(digits, accent)
            }
            say(words(top) + ["over"] + words(bottom))
        }
        place += 3
        readUnits(isOne: false)
        return true
    }

    // MARK: Codes

    /// The number in "MG1655", "KD-0142" or "3T3", and long rows such as "12-345-6789".
    private mutating func readCode(_ digits: String) -> Bool {
        var isCode = false
        if touching(place) != nil, let last = piece(place - 1) {
            isCode = isLetters(last) || ["-", "_"].contains(last.text) && touching(place - 1) != nil
                && (isLetters(piece(place - 2)) || self.digits(piece(place - 2)) != nil)
        }
        let isRow = touching(place + 1)?.text == "-" && self.digits(touching(place + 2)) != nil
            && touching(place + 3)?.text == "-" && self.digits(touching(place + 4)) != nil
        if let next = touching(place + 1), isLetters(next), !isUnit(at: place + 1),
            !["st", "nd", "rd", "th", "e", "x"].contains(next.text) {
            isCode = isCode || next.text.count < 3 || !isKnown(next.text)
        }
        guard isCode || isRow else { return false }
        say(NumberWords.code(digits, accent))
        place += 1
        return true
    }

    // MARK: After a number

    /// "10⁸", "10^8" and "1.5e6". Kept as "to the eight", which is how it is said at the bench.
    private mutating func readPower(isAfterTen: Bool) -> Bool {
        if case .raised(let digits)? = touching(place)?.kind {
            place += 1
            sayPower(digits)
        } else if touching(place)?.text == "^" || touching(place)?.text == "e" {
            let isShort = piece(place)?.text == "e"
            let isMinus = touching(place + 1)?.text == "-"
            guard let digits = digits(touching(place + (isMinus ? 2 : 1))) else { return false }
            place += isMinus ? 3 : 2
            if isShort { say(["times", "ten"]) }
            sayPower((isMinus ? "-" : "") + digits)
        } else {
            return false
        }
        readUnits(isOne: false)
        return true
    }

    private mutating func sayPower(_ digits: String) {
        let number = digits.filter(\.isNumber)
        say(["to", "the"] + (digits.hasPrefix("-") ? ["minus"] : []) + NumberWords.cardinal(number.isEmpty ? "0" : number, accent))
    }

    /// A raised number that follows letters: "m²", "Ca²⁺".
    mutating func readRaised(_ digits: String) {
        place += 1
        switch digits {
        case "2" where !isAtStart: say("squared")
        case "3" where !isAtStart: say("cubed")
        default:
            let number = digits.filter(\.isNumber)
            if !number.isEmpty { say(NumberWords.cardinal(number, accent)) }
            if digits.contains("+") { say("plus") }
            if digits.contains("-") { say("minus") }
        }
    }

    /// "3rd", the "5'" of an end of DNA, and "2x50".
    private mutating func readEnding(_ whole: String, _ part: String?) -> Bool {
        guard let next = piece(place) else { return false }
        if part == nil, !next.isSpaced, ["st", "nd", "rd", "th"].contains(next.text.lowercased()) {
            let count = NumberWords.cardinal(whole, accent).count
            items.removeLast(min(count, items.count))
            say(NumberWords.ordinal(whole, accent))
            place += 1
            return true
        }
        if !next.isSpaced, next.text == "'" {
            say("prime")
            place += 1
            if touching(place)?.text == "-", digits(touching(place + 1)) != nil { say("to"); place += 1 }
            return true
        }
        if ["x", "X", "×"].contains(next.text), let after = piece(place + 1), after.isSpaced == next.isSpaced,
            case .number = after.kind {
            say("times")
            place += 1
            return true
        }
        return readDayHalfAfterHour(whole)
    }

    private mutating func readDayHalfAfterHour(_ whole: String) -> Bool {
        guard let hour = Int(whole), (1...12).contains(hour), ["am", "pm", "a", "p"].contains(piece(place)?.text.lowercased()) else {
            return false
        }
        let start = place
        readDayHalf()
        return place > start
    }

    /// "5-10" and "4°C-8°C". A falling pair is not a range.
    private mutating func readRange(from low: Double?) {
        guard let dash = piece(place), ["-", "–"].contains(dash.text), let next = piece(place + 1), next.isSpaced == dash.isSpaced,
            case .number(let whole, let part) = next.kind, let low, let high = Double("\(whole).\(part ?? "0")") else { return }
        if high > low {
            say("to")
        } else if !dash.isSpaced {
            say("dash")
        } else {
            return
        }
        place += 1
        readNumber(whole, part, isRangeEnd: true)
    }

    // MARK: Units

    private func isUnit(at index: Int) -> Bool {
        guard index < pieces.count else { return false }
        return unit(at: index, isOne: false) != nil
    }

    /// The longest unit that starts at `index`, and where it ends.
    private func unit(at index: Int, isOne: Bool) -> (words: [String], end: Int)? {
        guard let first = piece(index) else { return nil }
        if ["x", "×"].contains(first.text), piece(index + 1)?.text == "g", isEnd(index + 2),
            let words = units.words(for: "× g", isOne: isOne) {
            return (words, index + 2)
        }
        if first.text == "%", ["w", "v"].contains(piece(index + 1)?.text),
            touching(index + 2)?.text == "/", touching(index + 3)?.text == "v",
            let words = units.words(for: "% " + text(index + 1..<index + 4), isOne: isOne) {
            return (words, index + 4)
        }
        for stop in stride(from: min(end(from: index), index + 8), to: index, by: -1) {
            guard isEnd(stop) || touching(stop)?.text == "/" else { continue }
            // The U of "96 U-bottom plates" is not a unit.
            if touching(stop)?.text == "-", isLetters(touching(stop + 1)) { continue }
            if let words = units.words(for: text(index..<stop), isOne: isOne) { return (words, stop) }
        }
        return nil
    }

    private mutating func readUnits(isOne: Bool) {
        guard let found = unit(at: place, isOne: isOne) else { return }
        say(found.words)
        place = found.end
    }

    /// "Volume in µL", "per mL": a unit with no number.
    mutating func readUnitAlone() -> Bool {
        for stop in stride(from: min(end(from: place), place + 8), to: place, by: -1) {
            let symbol = text(place..<stop)
            guard isEnd(stop) || touching(stop)?.text == "/", UnitWords.isClear(symbol) else { continue }
            let isAfterPer = items.last?.kind == .word("per") || items.last?.kind == .word("slash")
            guard let words = units.words(for: symbol, isOne: isAfterPer) else { continue }
            say(words)
            place = stop
            return true
        }
        return false
    }
}
