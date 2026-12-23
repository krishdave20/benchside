import Foundation

/// A time to wait, found in the words of a step.
struct FoundTime: Hashable, Sendable {
    /// As the step has it, such as "20 to 30 minutes".
    let words: String
    /// One for a clear time. Both ends of a range, or every time in "24, 48 or 72 hours", because the
    /// person picks and the app never does. None for "overnight".
    let choices: [TimerProgram]
    /// "Overnight", or "3 hours to overnight". The person types the time in.
    var isOpen = false
}

/// Finds the waits in a step that was saved without a timer for them.
///
/// It is worked out each time the step is shown, so a protocol saved long ago has it too and nothing in
/// it changes. `StepReader` is for pasted text, where the person is there to answer a question.
/// Here nobody is asked, so a time that may not be a wait is left out.
enum StepWaits {
    /// Shorter than this is over before the phone is back on the bench.
    private static let shortest = TimeSpan(5, .seconds)
    /// Longer than this is a plan for the week and not a timer.
    private static let longest = TimeSpan(72, .hours)

    static func find(in step: ProtocolStep) -> [FoundTime] {
        let sentences = step.sentences
        // A cycler does the timing. Its program is all or nothing.
        if sentences.contains(where: { $0.localizedStandardContains("cycle") && $0.contains(/\d\s*(?:x|×)?\s*cycles?\b/.ignoresCase()) }) {
            return StepCycles.read(sentences).map { [$0] } ?? []
        }
        return sentences.flatMap(times)
    }

    /// The timers to offer: each one once, and none that the step has already.
    static func offers(for step: ProtocolStep) -> [TimerProgram] {
        var saved: Set<TimerProgram> = []
        if let timer = step.timer { saved = Set([timer] + (timer.waits ?? []).map { .single($0.time) }) }
        return find(in: step).flatMap(\.choices).reduce(into: []) { offers, choice in
            if !saved.contains(choice), !offers.contains(choice) { offers.append(choice) }
        }
    }

    static func hasOpenTime(_ step: ProtocolStep) -> Bool { find(in: step).contains(where: \.isOpen) }

    /// True if a sentence has any time in it, also one that is not a wait, such as "within 15 min".
    static func mentionsTime(_ sentence: String) -> Bool { !mentions(in: sentence).isEmpty }

    // MARK: One sentence

    private static func times(in text: String) -> [FoundTime] {
        let all = mentions(in: text)
        // "Use methanol for 10 minutes instead" is another way to do it.
        guard !all.isEmpty, !text.localizedStandardContains("instead") else { return [] }
        return all.compactMap { mention in
            guard isWait(mention, among: all, in: text) else { return nil }
            let words = String(text[mention.range])
            guard mention.times.allSatisfy({ $0 >= shortest && $0 <= longest }) else { return nil }
            let count = mention.times.count == 1 ? repeats(mention, in: text) : 1
            return FoundTime(
                words: words, choices: mention.times.compactMap { .waits([StepWait(time: $0, count: count)]) }, isOpen: mention.isOpen)
        }
    }

    private struct Found {
        var range: Range<String.Index>
        var times: [TimeSpan]
        /// "Overnight", or "3 hours to overnight".
        var isOpen = false
        /// Something about the number itself is unclear.
        var isDoubtful = false
        var unitScale = 1.0
        var hasRange = false
    }

    private static func mentions(in text: String) -> [Found] {
        var found: [Found] = []
        // Patterns are slow to start, and most sentences have no number in them.
        let lower = text.lowercased()
        guard lower.contains(where: \.isNumber) || ["overnight", "o/n", "an hour"].contains(where: lower.contains) else { return [] }
        let pattern = /(?<n>\d+(?:[.,]\d+)*)\s*-?\s?(?<u>[A-Za-z]+)(?![A-Za-z0-9])|\b(?<one>half\s+an\s+hour|an\s+hour)\b|\b(?<open>overnight|o\/n)\b/
        for match in text.matches(of: pattern.ignoresCase()) {
            var next: Found
            if let open = match.open {
                next = Found(range: open.startIndex..<open.endIndex, times: [], isOpen: true)
            } else if let one = match.one {
                next = Found(range: match.range, times: [TimeSpan(one.lowercased().hasPrefix("half") ? 30 : 60, .minutes)])
            } else {
                guard let digits = match.n, let word = match.u, let unit = StepReader.timeUnit(word) else { continue }
                next = number(digits, unit, at: match.range, in: text)
                // "1 h 30 min" is one time.
                if let last = found.last, last.times.count == 1, !last.hasRange, !last.isDoubtful, !next.isDoubtful, !next.hasRange,
                    unit.scale < last.unitScale, let part = next.times.first,
                    text[last.range.upperBound..<next.range.lowerBound].wholeMatch(of: /\s*(?:and\s+)?/) != nil {
                    found[found.count - 1].times = [last.times[0] + part]
                    found[found.count - 1].range = last.range.lowerBound..<next.range.upperBound
                    found[found.count - 1].unitScale = unit.scale
                    continue
                }
            }
            // "30 seconds to 2 minutes" and "3 hours to overnight" are ranges too.
            if let last = found.last, last.range.upperBound <= next.range.lowerBound,
                text[last.range.upperBound..<next.range.lowerBound].wholeMatch(of: /\s*(?:to|-|–|—)\s*/.ignoresCase()) != nil {
                next = Found(
                    range: last.range.lowerBound..<next.range.upperBound, times: last.times + next.times,
                    isOpen: last.isOpen || next.isOpen, isDoubtful: last.isDoubtful || next.isDoubtful || last.hasRange || next.hasRange,
                    hasRange: true)
                found.removeLast()
            }
            found.append(next)
        }
        return found
    }

    /// The number, with what stands in front of it: "20 to 30 min", "24, 48 or 72 hours".
    private static func number(_ digits: Substring, _ unit: TimeSpan.Unit, at range: Range<String.Index>, in text: String) -> Found {
        let number = StepReader.Number(digits)
        var found = Found(range: range, times: number.readings.map { TimeSpan($0, unit) }, isDoubtful: !number.isClear, unitScale: unit.scale)
        let before = text[..<range.lowerBound]
        func values(_ text: Substring) -> [Double] { text.matches(of: /\d+(?:\.\d+)?/).compactMap { Double($0.output) } }
        func widen(to start: String.Index, _ lower: [Double]) {
            guard found.times.count == 1, let high = number.readings.first else { return found.isDoubtful = true }
            let isRising = zip(lower, lower.dropFirst() + [high]).allSatisfy { $0 < $1 }
            found.times = lower.map { TimeSpan($0, unit) } + found.times
            found.range = start..<range.upperBound
            found.isDoubtful = found.isDoubtful || !isRising
            found.hasRange = true
        }
        if let list = before.firstMatch(of: /(?:\d+(?:\.\d+)?,\s*)+\d+(?:\.\d+)?,?\s+or\s+$/) {
            widen(to: list.range.lowerBound, values(text[list.range]))
        } else if before.contains(/(?:\d,\s*\d+(?:\.\d+)?,?\s+and\s+|±\s*|\+\/-\s*)$/) {
            // "At 0, 2, 4 and 24 h", and "5 ± 1 min".
            found.isDoubtful = true
        } else if let low = before.firstMatch(of: /(?<n>\d+(?:\.\d+)?)\s*(?:-|−|–|—|to|or)\s*$/.ignoresCase()) {
            widen(to: low.range.lowerBound, values(low.n))
        } else if let low = before.firstMatch(of: /\bbetween\s+(?<n>\d+(?:\.\d+)?)\s+and\s+$/.ignoresCase()) {
            widen(to: low.n.startIndex, values(low.n))
        }
        // "T4 h", "1/2 h", "13 000 s" and "step 3-5 min": the digits are not the whole story.
        let rest = text[..<found.range.lowerBound]
        if rest.last.map({ $0.isLetter || $0.isNumber || "./,½¼¾⅓⅔".contains($0) }) == true
            || rest.contains(/(?:\d\s+|\/\s*|[½¼¾⅓⅔]\s*|\b(?:steps?|no\.|day|section)\s*)$/.ignoresCase()) { found.isDoubtful = true }
        return found
    }

    // MARK: Is it a wait?

    private static func isWait(_ mention: Found, among all: [Found], in text: String) -> Bool {
        guard !mention.isDoubtful else { return false }
        let before = text[..<mention.range.lowerBound]
        let after = text[mention.range.upperBound...]
        if mention.isOpen {
            // "The overnight culture" is a thing.
            if before.contains(/\b(?:an?|the|this|your)\s*$/.ignoresCase()) || after.contains(/^\s+(?:cultures?|growth|starter|grown)\b/.ignoresCase()) {
                return false
            }
        }
        // "16 to 18 h (24 h for some of them)" already has its time.
        if let open = before.lastIndex(of: "("), !before[open...].contains(")") {
            let close = after.firstIndex(of: ")") ?? text.endIndex
            if all.contains(where: { $0.range.upperBound <= open || $0.range.lowerBound > close }) { return false }
        }
        // "Every", "within", "up to", "after the" and "with 16 hours light".
        let limits = /(?:\b(?:every|each|per|within|up\s+to|than|under|over|after|until|by|in|with|the|first|last|next|past|total|total\s+of|exceed|exceeding|most|maximum|max|maximum\s+of|max\.?|limit|limit\s+of)|[<>≤≥~])\s*(?:(?:about|around|approximately|approx\.?|ca\.?|roughly|~|a|an|the|another)\s*)*$/
        if before.contains(limits.ignoresCase()) { return false }
        // "30 minutes per section", "90 minutes in total", "2 days later", "5-min intervals".
        let endings = /^\s*-?\s*(?:in\s+total|total|altogether|later|earlier|ago|old|prior|apart|intervals?|or\s+less|at\s+(?:the\s+)?most|max(?:imum)?|per|\/|light|on\b|off\b)\b/
        if after.contains(endings.ignoresCase()) { return false }
        // "Plate 24 hours before", but "let it run for 5 minutes before work" is a wait.
        if after.contains(/^\s*(?:before|ahead)\b/.ignoresCase()), !before.contains(/\bfor\s+(?:at\s+least\s+|about\s+)?$/.ignoresCase()) { return false }
        // Only this part of the sentence: "Do not vortex, wait 5 min" is clear.
        let clause = before.split(separator: /[,;(]\s*/, omittingEmptySubsequences: false).last ?? before
        // How long something lasts, or must not last.
        let states = /\b(?:not|don't|never|avoid|persists?|lasts?|lasting|stays?|keeps|expires?|takes?|taking|took|stable|good|half-life|doubl\w+|(?:can|may)\s+be\s+(?:kept|stored))\b/
        return !clause.contains(states.ignoresCase())
    }

    /// "3 x 5 min", "2 changes of 5 minutes", "3 times, 5 min each". Nothing else says it clearly: "3 times
    /// for 5 minutes" could be 5 minutes for all three, so that is one timer to start again.
    private static func repeats(_ mention: Found, in text: String) -> Int {
        let before = text[..<mention.range.lowerBound]
        let after = text[mention.range.upperBound...]
        // Not the 3 of "2 to 3 changes".
        guard !before.contains(/\d\s*(?:-|–|to|or)\s*\d+\s*(?:x|×|\w+)?\s*(?:of|,)?\s*$/.ignoresCase()) else { return 1 }
        let front = before.firstMatch(of: /(?:^|[^\d.,\/:])(\d{1,2})\s*[x×]\s*$/.ignoresCase())
            ?? before.firstMatch(of: /(?:^|[^\d.,\/:])(\d{1,2})\s+(?:changes|washes|rinses|rounds|baths)\s+of\s+$/.ignoresCase())
        let each = after.contains(/^\s*each\b/.ignoresCase())
            ? before.firstMatch(of: /(?:^|[^\d.,\/:])(\d{1,2})\s*(?:x|×|times|changes|washes|rinses)\s*,\s*$/.ignoresCase()) : nil
        guard let count = (front ?? each).flatMap({ Int($0.1) }), (2...10).contains(count) else { return 1 }
        return count
    }
}
