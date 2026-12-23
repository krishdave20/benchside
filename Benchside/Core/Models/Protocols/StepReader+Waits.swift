import Foundation

extension StepReader {
    /// Every time to wait in one line, in order. Each is read or unclear on its own, so "spin 1 min,
    /// then wait 5 to 10 min" has one that is settled and one to ask about.
    static func waits(in text: String) -> [Reading<StepWait>] {
        let times = joined(clearTimes(in: text) + unclearTimes(in: text), in: text)
        // "Mix 1 min, rest 5 min. Repeat." Both times are there, but not how it all goes together.
        let isRepeatedAsAWhole = text.contains(
            /\brepeat(?:ed|ing)?\b(?!\s+(?:the\s+)?steps?\b)|\d\s*[x×]\s*[(\[]|\b(?:\d+|\w+)\s+cycles\b/.ignoresCase())
        let repeats = times.map { Repeats(text, $0.range) }
        let countsForSeveral = times.count > 1 ? repeats.compactMap(\.countAfter).first : nil
        return zip(times.indices, times).map { index, time in
            let counts = countsForSeveral.map { [$0, 1] } ?? repeats[index].counts
            var options: [StepWait] = []
            for count in counts {
                for value in time.options where value.baseValue > 0 && !options.contains(StepWait(time: value, count: count)) {
                    options.append(StepWait(time: value, count: count))
                }
            }
            let isClear = !time.isDoubtful && !isRepeatedAsAWhole && !repeats[index].isDoubtful && countsForSeveral == nil
                && isApart(index, times, in: text)
            if isClear, options.count == 1, let wait = options.first { return .read(wait) }
            return .unclear(options)
        }
    }

    // MARK: Finding times

    private static func clearTimes(in text: String) -> [Mention<TimeSpan>] {
        var found: [Mention<TimeSpan>] = []
        // A digit may follow the unit only if it starts the next part, as in "1h30min".
        let pattern = /(?<n>\d+(?:[.,]\d+)*|[.,]\d+)\s*-?(?<u>[A-Za-z]+)(?![A-Za-z]|\d+(?!\d*\s*[ms]))/
        for match in text.matches(of: pattern) {
            guard let unit = timeUnit(match.u) else { continue }
            var mention = Mention(range: match.range, number: Number(match.n)) { TimeSpan($0, unit) }
            // "1 h 30 min" is one time, if nothing but a space or "and" is between the parts.
            if let last = found.last, last.options.count == 1, let whole = last.options.first,
                let part = mention.clear, part.baseValue < last.unitScale,
                text[last.range.upperBound..<match.range.lowerBound].wholeMatch(of: /\s*(?:and\s+)?/) != nil {
                found[found.count - 1].extend(to: match.range, with: whole + part, unitScale: unit.scale)
                continue
            }
            mention.unitScale = unit.scale
            // In "3x5 min" the x belongs to the count, not to the number.
            let whole = Place(text, match.range)
            let place = Place(before: whole.before.replacing(/(?:\d{1,2}\s*(?:[-–]|to|or)\s*)?\d\s*[x×]\s*$/, with: ""), after: whole.after)
            mention.check(place, repeats: false) { TimeSpan($0, unit) }
            // "After the 5 min" looks back at a time from before.
            if place.before.contains(/\b(?:the|total(?:\s+of)?:?)\s*$/.ignoresCase()) { mention.isDoubtful = true }
            found.append(mention)
        }
        for index in found.indices where text[found[index].range.upperBound...].contains(/^\s*(?:in\s+)?(?:total|altogether)\b/.ignoresCase()) {
            found[index].isDoubtful = true
        }
        return found
    }

    /// Times that are there but cannot be read for sure: "overnight", "5 m", "for 10".
    private static func unclearTimes(in text: String) -> [Mention<TimeSpan>] {
        // Lowercase m could be minutes or meters. Capital M is molar.
        let bare = text.matches(of: /(\d+(?:\.\d+)?)\s*(?:m|['′])(?![A-Za-z0-9'′\-])/).filter { match in
            // 5' and 3' are also the ends of DNA.
            text[match.range.upperBound...].firstMatch(of: /^\s*(?:end|UTR|cap|phos|over|to\b)/) == nil
                && text[..<match.range.lowerBound].last.map { $0 == "-" || $0.isLetter } != true
        }
        var found = bare.map { match in
            Mention(range: match.range, doubtful: Double(match.1).map { [TimeSpan($0, .minutes)] } ?? [])
        }
        // "Time (min): 5", from the heading of a table.
        for match in text.matches(of: /\((?<u>[A-Za-z]+)\):\s*(?<n>[\d.,–-]+)/) {
            guard let unit = timeUnit(match.u) else { continue }
            found.append(Mention(range: match.range, doubtful: Double(match.n).map { [TimeSpan($0, unit)] } ?? []))
        }
        // What was already found must not be found again. Same length, so the places still match.
        var masked = Array(text)
        for range in (clearTimes(in: text) + found).map(\.range) {
            let start = text.distance(from: text.startIndex, to: range.lowerBound)
            for index in start..<(start + text.distance(from: range.lowerBound, to: range.upperBound)) { masked[index] = "\u{1}" }
        }
        let rest = String(masked)
        let vague = /\b(?:overnight|o\/n|minutes?|mins|hours?|hrs?|seconds|secs|days)\b|\bfor\s+\d+(?:[.,:]\d+)*\s*(?:$|[,;)|]|\.(?:\s|$))/
        for match in rest.matches(of: vague.ignoresCase()) {
            let start = text.index(text.startIndex, offsetBy: rest.distance(from: rest.startIndex, to: match.range.lowerBound))
            let end = text.index(start, offsetBy: rest.distance(from: match.range.lowerBound, to: match.range.upperBound))
            found.append(Mention(range: start..<end, doubtful: []))
        }
        return found
    }

    /// In order, with choices made into one: "5 min or 10 min" and "5 min or overnight".
    private static func joined(_ times: [Mention<TimeSpan>], in text: String) -> [Mention<TimeSpan>] {
        times.sorted { $0.range.lowerBound < $1.range.lowerBound }.reduce(into: []) { result, time in
            guard let last = result.last, last.range.upperBound <= time.range.lowerBound else { return result.append(time) }
            let between = text[last.range.upperBound..<time.range.lowerBound]
            let isChoice = between.wholeMatch(of: /\s*[,(]?\s*(?:or|to|-|–)\s*/.ignoresCase()) != nil
            // "Overnight (o/n)" is one question, not two.
            let isSameQuestion = last.options.isEmpty && time.options.isEmpty
            guard isChoice || isSameQuestion else { return result.append(time) }
            result[result.count - 1].range = last.range.lowerBound..<time.range.upperBound
            result[result.count - 1].doubt(last.options + time.options)
        }
    }

    /// Two waits need something between them that says they are two, such as a comma or "then".
    private static func isApart(_ index: Int, _ times: [Mention<TimeSpan>], in text: String) -> Bool {
        func isApart(_ a: Mention<TimeSpan>, _ b: Mention<TimeSpan>) -> Bool {
            guard a.range.upperBound <= b.range.lowerBound else { return false }
            return text[a.range.upperBound..<b.range.lowerBound]
                .contains(/[,;.:|(\/+&]|\b(?:then|and|followed|before|after|plus)\b/.ignoresCase())
        }
        return (index == 0 || isApart(times[index - 1], times[index]))
            && (index == times.count - 1 || isApart(times[index], times[index + 1]))
    }

    // MARK: Counts

    /// How often a wait is done, from the words around it.
    private struct Repeats {
        var counts = [1]
        var isDoubtful = false
        /// A count after the time, such as "5 min, 3 times". With several times in the line it could
        /// belong to all of them.
        var countAfter: Int?

        init(_ text: String, _ range: Range<String.Index>) {
            let place = Place(text, range)
            // Without the 5 in "3 x 5-10 min".
            let before = place.before.replacing(/[-−]?\d+(?:\.\d+)?\s*(?:[-−–—~±]|\+\/-|(?:to|or|and)\s+)\s*$/, with: "")
            let after = place.after
            if let match = before.firstMatch(of: /(\d{1,2})\s*(?:[-–]|to|or)\s*(\d{1,2})\s*[x×]\s*$/),
                let low = Int(match.1), let high = Int(match.2) {
                // "2-3 x 5 min"
                (counts, isDoubtful) = ([low, high], true)
            } else if let match = before.firstMatch(of: /(?:^|[^\d.,\/])(\d{1,2})\s*(?:[x×]|times)\s*$/.ignoresCase()) {
                read(match.1)
            } else if let match = before.firstMatch(
                of: /\b(\d{1,2}|two|three|four|five|six|seven|eight|nine|ten)\s*(?:[x×]|times|washes|rinses|rounds|spins)(,?\s+|\s+of\s+)$/.ignoresCase()),
                match.2.contains("of") || after.contains(/^\s*each\b/) {
                // "3 washes of 5 min" and "3 times, 5 min each"
                read(match.1)
            } else if let match = after.firstMatch(of: /^\s*[x×]\s*(\d{1,2})(?![\d.,]*\s*[A-Za-z%°])/) {
                read(match.1)
                countAfter = counts.first
            } else if let match = after.firstMatch(of: /^\s*,?\s*\(?\s*(\d{1,2}|two|three|four|five|six|seven|eight|nine|ten)\s*(?:[x×](?!\s*g\b)(?!\s+(?!(?:with|each|in|at|on|and|total|per|for|using|then|or|until|by|from|of|wash|washes|rinses|rounds|spins)\b)[a-z])|times\b)(?!\s*\d)/.ignoresCase()) {
                // Not the speed in "3 min, 50 x g" or the strength in "5 min, 10x buffer".
                read(match.1)
                countAfter = counts.first
            } else if let match = after.firstMatch(of: /^\s*,?\s*\(?\s*(twice|thrice)\b/.ignoresCase()) {
                read(match.1)
                countAfter = counts.first
            } else if place.isRepeated, !after.contains(/^\s*[,(]\s*\d+\s*[x×]\s*\d/) {
                // "3 times for 5 min" may be 5 min each, or 5 min for all three.
                isDoubtful = true
                let clause = before.split(separator: /[,;]\s|\.\s/, omittingEmptySubsequences: false).last ?? ""
                let count = clause.firstMatch(of: /\b(\d{1,2}|two|three|four|five|six|seven|eight|nine|ten)\s*(?:[x×]|times)|\b(twice|thrice)\b/.ignoresCase())
                    .flatMap { Self.number($0.1 ?? $0.2 ?? "") }
                if let count, count > 1 { counts = [count, 1] }
            }
        }

        private mutating func read(_ word: Substring) {
            guard let count = Self.number(word), count > 0 else { return isDoubtful = true }
            counts = [count]
        }

        private static func number(_ word: Substring) -> Int? {
            let words = ["", "", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
            return switch word.lowercased() {
            case "twice": 2
            case "thrice": 3
            case let word: Int(word) ?? words.firstIndex(of: word)
            }
        }
    }
}
