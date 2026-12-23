import Foundation

extension StepReader {
    /// A number as typed. Commas and points mean different things in different countries, so
    /// some have two readings.
    struct Number {
        var readings: [Double]
        var isClear: Bool

        /// `groupsAreClear` is for values where "12,000" can only mean twelve thousand.
        init(_ text: Substring, groupsAreClear: Bool = false) {
            let text = String(text)
            let grouped = text.contains(/^\d{1,3}(?:[.,]\d{3})+$/)
            let joined = Double(text.filter(\.isNumber))
            let decimal = Double(text.replacingOccurrences(of: ",", with: "."))
            if !text.contains(",") && !(grouped && groupsAreClear) && decimal != nil {
                readings = [decimal].compactMap { $0 }
                isClear = true
            } else if grouped, groupsAreClear, !text.contains(".") {
                readings = [joined].compactMap { $0 }
                isClear = true
            } else {
                readings = (grouped ? [joined, decimal] : [decimal]).compactMap { $0 }
                isClear = false
            }
        }
    }

    /// One number with its unit, found in the text.
    struct Mention<Value: Hashable & Sendable> {
        var range: Range<String.Index>
        var options: [Value]
        var isDoubtful: Bool
        var unitScale = 1.0

        init(range: Range<String.Index>, number: Number, make: (Double) -> Value) {
            self.range = range
            options = number.readings.map(make)
            isDoubtful = !number.isClear
        }

        /// Something that is there and cannot be read for sure.
        init(range: Range<String.Index>, doubtful options: [Value]) {
            (self.range, self.options, isDoubtful) = (range, options, true)
        }

        /// The value, if there is only one way to read it.
        var clear: Value? { isDoubtful || options.count != 1 ? nil : options.first }

        mutating func doubt(_ options: [Value]) {
            self.options = options
            isDoubtful = true
        }

        mutating func extend(to end: Range<String.Index>, with value: Value, unitScale: Double) {
            range = range.lowerBound..<end.upperBound
            options = [value]
            self.unitScale = unitScale
        }

        /// Looks at the words on both sides for anything that changes the meaning.
        /// Times count their repeats on their own, so they pass false.
        mutating func check(_ place: Place, repeats: Bool = true, make: (Double) -> Value) {
            if place.isPartOfNumber {
                // "13 000" and "1/2": the digits found are not the whole number.
                doubt([])
            } else if let low = place.rangeStart {
                // "5 ± 1 min" is about the 5.
                doubt(place.isTolerance ? [make(low)] : [make(low)] + options)
            } else if place.isQualified || (repeats && place.isRepeated) {
                isDoubtful = true
            }
        }
    }

    /// The text before and after a number.
    struct Place {
        let before: Substring
        let after: Substring

        init(_ text: String, _ range: Range<String.Index>) {
            before = text[..<range.lowerBound]
            after = text[range.upperBound...]
        }

        init(before: Substring, after: Substring) { (self.before, self.after) = (before, after) }

        var isPartOfNumber: Bool {
            before.contains(/(?:\d\s|[\/½¼¾⅓⅔.,]\s*)$/) && !before.contains(/[.,]\s+$/)
        }

        /// The 5 in "5-10 min", "5 to 10 min" and "5 ± 1 min".
        var rangeStart: Double? {
            before.firstMatch(of: /([-−]?\d+(?:\.\d+)?)\s*(?:[-−–—~±]|\+\/-|(?:to|or|and)\s+[-−]?)\s*$/)
                .flatMap { Double($0.1.replacingOccurrences(of: "−", with: "-")) }
        }

        var isTolerance: Bool { before.contains(/(?:±|\+\/-)\s*$/) }

        var isQualified: Bool {
            before.contains(
                /(?:\b(?:every|each|per|within|up to|less than|more than|under|over|after|before|at least|at most|first|last)|[<>≤≥~])\s*$/
                    .ignoresCase())
                // "T4" and "at37" run into the number. A dash is looked at with the sign.
                || before.last?.isLetter == true
        }

        /// "3x with buffer" is a repeat, and "1x buffer" is a strength.
        ///
        /// "3 x 5 min", "5 min x 3", "three times for 5 min", "5 min each".
        var isRepeated: Bool {
            // Only this part of the sentence. "Invert 10 times, then wait 5 min" is clear.
            let clause = before.split(separator: /[,;]\s|\.\s/, omittingEmptySubsequences: false).last ?? before
            return clause.contains(/\b(?:twice|thrice|times)\b|\d\s*[x×]\s*$|\d[x×]\s+(?:for|with|in)\b/.ignoresCase())
                || after.contains(/^\s*[(,]?\s*(?:\/|[x×*]\s*\d|(?:each|per|every|twice|thrice|or|to\s+\d)\b|\d+\s*(?:x|×|times)(?!\s*g\b)|\w+\s+times\b|repeat)/.ignoresCase())
        }
    }
}
