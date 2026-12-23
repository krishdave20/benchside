import Foundation

/// Finds a time, a temperature and a centrifuge speed in one line of a protocol.
///
/// The rule is to never guess. A number counts as read only if there is one of its kind in the
/// line and nothing near it changes what it means, such as "every 5 min" or "5-10 min".
/// Everything else is marked unclear, with the likely meanings to pick from.
enum StepReader {
    static func time(in text: String) -> Reading<TimeSpan> {
        var found: [Mention<TimeSpan>] = []
        // A digit may follow the unit only if it starts the next part, as in "1h30min".
        let pattern = /(?<n>\d+(?:[.,]\d+)*|[.,]\d+)\s*-?(?<u>[A-Za-z]+)(?![A-Za-z]|\d+(?!\d*\s*[ms]))/
        for match in text.matches(of: pattern) {
            guard let unit = timeUnit(match.u) else { continue }
            let place = Place(text, match.range)
            var mention = Mention(range: match.range, number: Number(match.n)) { TimeSpan($0, unit) }
            // "1 h 30 min" is one time, if nothing but a space or "and" is between the parts.
            if let last = found.last, last.options.count == 1, let whole = last.options.first,
                let part = mention.clear, part.baseValue < last.unitScale,
                text[last.range.upperBound..<match.range.lowerBound].wholeMatch(of: /\s*(?:and\s+)?/) != nil {
                found[found.count - 1].extend(to: match.range, with: whole + part, unitScale: unit.scale)
                if place.isRepeated { found[found.count - 1].isDoubtful = true }
                continue
            }
            mention.unitScale = unit.scale
            mention.check(place) { TimeSpan($0, unit) }
            found.append(mention)
        }
        // Lowercase m could be minutes or meters. Capital M is molar.
        let bare = text.matches(of: /(\d+(?:\.\d+)?)\s*(?:m|['′])(?![A-Za-z0-9'′\-])/).filter { match in
            // 5' and 3' are also the ends of DNA.
            text[match.range.upperBound...].firstMatch(of: /^\s*(?:end|UTR|cap|phos|over|to\b)/) == nil
                && text[..<match.range.lowerBound].last.map { $0 == "-" || $0.isLetter } != true
        }
        let maybe = bare.compactMap { Double($0.1).map { TimeSpan($0, .minutes) } }
        let isVague = !bare.isEmpty
            || rest(of: text, without: found.map(\.range)).contains(
                /\b(?:overnight|o\/n|minutes?|mins|hours?|hrs?|seconds|secs|days)\b|\bfor\s+\d+(?:[.,:]\d+)*\s*(?:$|[,;)]|\.(?:\s|$))/
                    .ignoresCase())
        return settle(found, extra: maybe, isVague: isVague, repeatsMatter: true) { $0.baseValue > 0 }
    }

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
        return settle(found, isVague: isVague, repeatsMatter: false, isPossible: \.isPossible)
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
        return settle(found, isVague: isVague, repeatsMatter: false, isPossible: \.isPossible)
    }

    // MARK: Parts

    /// One letter only counts in lowercase: 16S is ribosomal RNA, not 16 seconds.
    private static func timeUnit(_ word: Substring) -> TimeSpan.Unit? {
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
        _ found: [Mention<Value>], extra: [Value] = [], isVague: Bool, repeatsMatter: Bool,
        isPossible: (Value) -> Bool
    ) -> Reading<Value> {
        var options: [Value] = []
        for value in found.flatMap(\.options) + extra where isPossible(value) && !options.contains(value) {
            options.append(value)
        }
        guard isVague || !found.isEmpty else { return .none }
        // The same temperature twice is one temperature. The same time twice is two waits.
        let isOne = options.count == 1 && (found.count == 1 || !repeatsMatter)
        if isOne, !isVague, let value = options.first, !found.contains(where: \.isDoubtful) { return .read(value) }
        return .unclear(options)
    }
}
