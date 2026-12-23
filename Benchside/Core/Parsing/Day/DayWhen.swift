import Foundation

/// Takes the time, the length and the day out of a line, and leaves the rest of the words alone.
/// A number that could be anything else, such as "at 4 °C" or "1:50 dilution", stays in the words.
struct DayWhen {
    private(set) var rest: String
    private(set) var minute: Int?
    /// It was said, but today that time is over.
    private(set) var over: Int?
    private(set) var length: Int?
    private(set) var isTomorrow = false

    init(_ line: String) { rest = Self.digits(line) }

    /// `now` is in minutes after midnight.
    mutating func read(now: Int) {
        let typed = rest
        if let match = rest.firstMatch(of: /\b(?:tomorrow|tmrw|tmr)\b/.ignoresCase()) {
            isTomorrow = true
            take(match.range)
        }
        if let match = rest.firstMatch(of: /\btoday\b/.ignoresCase()) { take(match.range) }
        // "Every 20 min" is a reminder, and "3 x 5 min" is not one length.
        let repeats = rest.contains(/\bevery\b|\d\s*[x\u{00D7}]\s*\d/.ignoresCase())
        if !repeats { readIn(now) }
        readRange(now)
        if minute == nil, over == nil { readClock(now) }
        if !repeats, length == nil { readLength() }
        if rest == typed { rest = typed.trimmed }
    }

    /// Cuts it out, with the comma or dash that joined it.
    private mutating func take(_ range: Range<String.Index>) {
        let before = String(rest[..<range.lowerBound]).replacing(/[\s,;:\u{2013}\u{2014}\-(]+$/, with: "")
        let after = String(rest[range.upperBound...]).replacing(/^[\s,;:.\u{2013}\u{2014}\-)]+/, with: "")
        rest = [before, after].filter { !$0.isBlank }.joined(separator: " ").trimmed
    }

    // MARK: When

    private mutating func set(_ hour: Int, _ minutes: Int, _ half: Substring?, now: Int) {
        guard let time = Self.time(hour, minutes, half, now: isTomorrow ? nil : now) else { return }
        if !isTomorrow, time < now { over = time } else { minute = time }
    }

    /// Minutes after midnight. Without am or pm it is the next time a clock shows it today, and for
    /// tomorrow the one in working hours. Nil if there is no such time.
    static func time(_ hour: Int, _ minutes: Int, _ half: Substring?, now: Int?) -> Int? {
        guard (0..<24).contains(hour), (0..<60).contains(minutes) else { return nil }
        if let half = half?.lowercased().first {
            guard (1...12).contains(hour) else { return nil }
            return (hour % 12 + (half == "p" ? 12 : 0)) * 60 + minutes
        }
        guard (1...12).contains(hour) else { return hour * 60 + minutes }
        let (early, late) = (hour % 12 * 60 + minutes, (hour % 12 + 12) * 60 + minutes)
        guard let now else { return (7..<12).contains(hour) ? early : late }
        return early >= now ? early : late
    }

    private mutating func readIn(_ now: Int) {
        guard let match = rest.firstMatch(of: /\bin\s+(\d{1,3})\s*(h|hrs?|hours?|m|mins?|minutes?)\b/.ignoresCase()),
            let number = Int(match.1)
        else { return }
        let time = now + (match.2.lowercased().hasPrefix("h") ? number * 60 : number)
        guard time < 24 * 60, !isTomorrow else { return }
        minute = time
        take(match.range)
    }

    /// "2 to 3 pm", "from 10:00 to 10:30".
    private mutating func readRange(_ now: Int) {
        let pattern = /(?:\b(?<lead>from|at)\s+)?\b(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\s*(?:-|\u{2013}|to|until)\s*(\d{1,2})(?::(\d{2}))?\s*(am|pm)?(?![\d:.%\u{00B0}])\b/
        guard minute == nil, let match = rest.firstMatch(of: pattern.ignoresCase()),
            match.lead != nil || match.4 != nil || match.7 != nil || match.3 != nil && match.6 != nil,
            !Self.isUnit(rest[match.range.upperBound...]), let from = Int(match.2), let to = Int(match.5)
        else { return }
        let end = Self.time(to, match.6.flatMap { Int($0) } ?? 0, match.7, now: isTomorrow ? nil : now)
        let start = Self.time(from, match.3.flatMap { Int($0) } ?? 0, match.4, now: isTomorrow ? nil : now)
        guard let end, var start else { return }
        // "2 to 3 pm" gives its half of the day to both.
        if match.4 == nil, let other = [start - 720, start + 720].first(where: { $0 >= 0 && $0 < end && end - $0 < 720 }),
            start >= end || end - start >= 720 { start = other }
        guard start < end else { return }
        if !isTomorrow, start < now { over = start } else { minute = start }
        length = end - start
        take(match.range)
    }

    private mutating func readClock(_ now: Int) {
        if let match = rest.firstMatch(of: /\b(?:at\s+)?(noon|midday)\b/.ignoresCase()) {
            set(12, 0, "pm", now: now)
            return take(match.range)
        }
        // "At 2", "at 14:30", "@ 2 pm". A number with more to it is not a clock.
        if let match = rest.firstMatch(of: /(?:\bat|\bfrom|@)\s*(\d{1,2})(?:[:.](\d{2}))?(?![\d.,:\/%\u{00B0}])\s*(am|pm|a\.m\.|p\.m\.)?(?![a-z0-9])/.ignoresCase()),
            match.3 != nil || !Self.isUnit(rest[match.range.upperBound...]), let hour = Int(match.1), hour < 24,
            match.2 == nil || match.3 != nil || !isAboutRatios
        {
            set(hour, match.2.flatMap { Int($0) } ?? 0, match.3, now: now)
            return take(match.range)
        }
        if let match = rest.firstMatch(of: /\b(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b/.ignoresCase()), let hour = Int(match.1) {
            guard Self.time(hour, 0, match.3, now: nil) != nil else { return }
            set(hour, match.2.flatMap { Int($0) } ?? 0, match.3, now: now)
            return take(match.range)
        }
        // A line can open with its time: "14:00 PCR". "1:50 dilution" is not one.
        if let match = rest.firstMatch(of: /^(\d{1,2}):(\d{2})(?!\S)/), let hour = Int(match.1), let minutes = Int(match.2),
            !isAboutRatios, !Self.isUnit(rest[match.range.upperBound...])
        {
            set(hour, minutes, nil, now: now)
            take(match.range)
        }
    }

    private var isAboutRatios: Bool { rest.contains(/dilut|ratio|\bmix/.ignoresCase()) }

    /// What follows says that the number before it was a temperature, a volume or a voltage.
    private static func isUnit(_ text: Substring) -> Bool {
        text.prefixMatch(of: /\s*(?:\u{00B0}|%|[cfxgkvwlm]\b|deg|rpm|volts?|watts?|[munk\u{00B5}\u{03BC}]?(?:l|g|m|mol)\b|times|kb|bp|hours?|hrs?|h\b|min)/.ignoresCase()) != nil
    }

    // MARK: How long

    private mutating func readLength() {
        let hours = /(?:\bfor\s+|\babout\s+|~\s*)?\b(\d{1,2}(?:\.\d{1,2})?)\s*(?:h|hrs?|hours?)(?:\s*(?:and\s+)?(\d{1,2})\s*(?:m|mins?|minutes?)?)?\b/
        let minutes = /(?:\bfor\s+|\babout\s+|~\s*)?\b(\d{1,3})(?:\s*(?:mins?|minutes?)|m)\b/
        let half = /(?:\bfor\s+|\babout\s+)?\b(?:(half\s+an?\s+hour)|(an\s+hour))\b/
        if let match = rest.firstMatch(of: half.ignoresCase()) {
            length = match.1 != nil ? 30 : 60
            take(match.range)
        } else if let match = rest.firstMatch(of: hours.ignoresCase()), let number = Double(match.1) {
            let total = Int((number * 60).rounded()) + (match.2.flatMap { Int($0) } ?? 0)
            guard (1...24 * 60).contains(total) else { return }
            length = total
            take(match.range)
        } else if let match = rest.firstMatch(of: minutes.ignoresCase()), let number = Int(match.1), number > 0 {
            length = number
            take(match.range)
        }
    }

    // MARK: Said aloud

    private static let numbers = [
        "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11,
        "twelve": 12, "fifteen": 15, "twenty": 20, "thirty": 30, "forty": 40, "forty five": 45, "fifty": 50, "ninety": 90,
    ]

    /// "At two" and "twenty minutes" in digits. Other number words stay words.
    private static func digits(_ line: String) -> String {
        let word = /\b(forty[\s-]five|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|thirty|forty|fifty|ninety)\b/
        var text = line
        for match in line.matches(of: word.ignoresCase()).reversed() {
            let before = line[..<match.range.lowerBound].lowercased()
            let after = line[match.range.upperBound...].lowercased()
            let isTime = before.hasSuffix("at ") || after.prefixMatch(of: /\s+(?:hours?|minutes?|mins?|am|pm)\b/) != nil
            guard isTime, let number = numbers[match.1.lowercased().replacing("-", with: " ")] else { continue }
            text.replaceSubrange(match.range, with: String(number))
        }
        return text
    }
}
