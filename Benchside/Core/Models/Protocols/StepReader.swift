import Foundation

/// Finds the times, the temperature and the centrifuge speed in one line of a protocol.
///
/// The rule is to never guess. A number counts as read only if nothing near it changes what
/// it means, such as "every 5 min" or "5-10 min". A line has one temperature and one speed, and can
/// have several times.
/// Everything else is marked unclear, with the likely meanings to pick from.
enum StepReader {
    static func temperature(in text: String, follows marker: Character? = nil) -> Reading<Temperature> {
        var found: [Mention<Temperature>] = []
        var isVague = false
        let pattern = /(?<n>\d+(?:[.,]\d+)*|[.,]\d+)\s*(?<u>℃|(?:[°º˚]|degrees?|deg\.?|o)\s*(?:C(?:elsius)?|F(?:ahrenheit)?)?|C)(?![A-Za-z0-9])/
        for match in text.matches(of: pattern) {
            let unit = match.u.filter { !$0.isWhitespace }
            if unit.contains("F") { isVague = true; continue }
            // "5 C-terminal", and "3 o" with nothing after it.
            if unit == "C", text[match.range.upperBound...].hasPrefix("-") { continue }
            if unit == "o" { continue }
            var mention = Mention(range: match.range, number: Number(match.n)) { Temperature($0, .celsius) }
            mention.check(Place(text, match.range)) { Temperature($0, .celsius) }
            sign(&mention, in: text, marker: marker)
            // "37°" has no letter, and "37 oC" is a degree sign that got lost in copying.
            if unit.hasPrefix("o") || !(unit.contains("C") || unit == "℃") { mention.isDoubtful = true }
            found.append(mention)
        }
        isVague = isVague || (!isSpin(text) && hasBareNumber(text, without: found.map(\.range)))
        return settle(found, isVague: isVague, isPossible: \.isPossible)
    }

    static func speed(in text: String) -> Reading<SpinSpeed> {
        var found: [Mention<SpinSpeed>] = []
        let pattern = /(?<n>\d+(?:[.,]\d+)*|[.,]\d+)\s*(?<k>k)?\s*(?<u>rpm|r\.p\.m\.?|rcf|[x×]\s*g|g)(?![A-Za-z0-9])/
        for match in text.matches(of: pattern.ignoresCase()) {
            let unit = match.u.lowercased()
            // Grams, unless the line is about a centrifuge.
            if unit == "g", !isSpin(text) { continue }
            let factor: Double = match.k == nil ? 1 : 1000
            let make: (Double) -> SpinSpeed = {
                unit.hasPrefix("r") && unit != "rcf"
                    ? .rpm(RotationalSpeed($0 * factor, .rpm)) : .force(CentrifugalForce($0 * factor, .timesGravity))
            }
            // Nobody spins at 12.5 × g with a comma, so 12,000 can only be twelve thousand.
            var mention = Mention(range: match.range, number: Number(match.n, groupsAreClear: true), make: make)
            mention.check(Place(text, match.range), make: make)
            if unit == "g" || match.k != nil { mention.isDoubtful = true }
            found.append(mention)
        }
        let isVague = isSpin(text) && hasBareNumber(text, without: found.map(\.range))
        return settle(found, isVague: isVague, isPossible: \.isPossible)
    }

    // MARK: Parts

    /// One letter only counts in lowercase: 16S is ribosomal RNA, not 16 seconds.
    static func timeUnit(_ word: Substring) -> TimeSpan.Unit? {
        switch word {
        case "s": return .seconds
        case "h": return .hours
        case "d": return .days
        default: break
        }
        return switch word.lowercased() {
        case "sec", "secs", "second", "seconds": .seconds
        case "min", "mins", "minute", "minutes": .minutes
        case "hr", "hrs", "hour", "hours": .hours
        case "day", "days": .days
        default: nil
        }
    }

    private static func isSpin(_ text: String) -> Bool {
        text.contains(/\b(?:spin|spun|centrifug\w*|pellet\w*)\b/.ignoresCase())
    }

    /// "at 37 for 5 min": a setting with no unit.
    private static func hasBareNumber(_ text: String, without ranges: [Range<String.Index>]) -> Bool {
        rest(of: text, without: ranges).contains(/\bat\s+[-−]?\d+(?:[.,]\d+)*\s*(?:for\b|$|[,;)]|\.(?:\s|$))/.ignoresCase())
    }

    private static func rest(of text: String, without ranges: [Range<String.Index>]) -> String {
        var rest = ""
        var start = text.startIndex
        for range in ranges {
            rest += text[start..<range.lowerBound] + "\u{1}"
            start = range.upperBound
        }
        return rest + text[start...]
    }

    /// A minus sign, a dash and a list bullet can all look the same.
    private static func sign(_ mention: inout Mention<Temperature>, in text: String, marker: Character?) {
        let before = text[..<mention.range.lowerBound]
        if Place(text, mention.range).rangeStart != nil {
            guard let high = mention.options.popLast() else { return }
            let negative = Temperature(baseValue: -high.baseValue)
            // "-20 to -80", then "4 -20", which could be a range or a minus sign.
            if before.contains(/(?:to|or|and)\s+[-−]$/) {
                mention.options.append(negative)
            } else {
                mention.options += before.contains(/\s[-−]$/) ? [high, negative] : [high]
            }
            return
        }
        let minus = mention.options.map { Temperature(baseValue: -$0.baseValue) }
        if before.contains(/\bminus\s+$/.ignoresCase()) {
            mention.options = minus
        } else if before.isEmpty, marker == "-" {
            mention.doubt(minus + mention.options)
        } else if let dash = before.firstMatch(of: /([-−–—])(\s*)$/) {
            let isAttached = dash.2.isEmpty && dash.1 != "–" && dash.1 != "—"
            let isApart = before[..<dash.range.lowerBound].last.map { $0.isWhitespace || $0 == "(" } ?? true
            if isAttached, isApart, !mention.isDoubtful {
                mention.options = minus
            } else {
                mention.doubt(minus + mention.options)
            }
        }
    }

    private static func settle<Value>(
        _ found: [Mention<Value>], isVague: Bool, isPossible: (Value) -> Bool
    ) -> Reading<Value> {
        var options: [Value] = []
        for value in found.flatMap(\.options) where isPossible(value) && !options.contains(value) {
            options.append(value)
        }
        guard isVague || !found.isEmpty else { return .none }
        // The same temperature twice is one temperature.
        if options.count == 1, !isVague, let value = options.first, !found.contains(where: \.isDoubtful) { return .read(value) }
        return .unclear(options)
    }
}
