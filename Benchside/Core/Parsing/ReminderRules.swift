/// "Remind me to take the plates out at nine" and "check the gel in twenty minutes".
struct ReminderRules: Sendable {
    let scanner: Scanner

    private static let openings = [
        "set a reminder for me", "set a reminder", "set reminder", "give me a reminder", "add a reminder", "remind me",
    ]

    func parse(_ utterance: Utterance) -> Utterance.Result? {
        let tokens = utterance.trimmed
        let opening = Self.openings.first(where: utterance.starts)
        // "Check the gel" on its own is not a request for a reminder. It needs a time.
        guard opening != nil || utterance.starts(with: "check") else { return nil }
        let start = opening.map { $0.split(separator: " ").count } ?? 0

        let found = when(in: tokens, from: start)
        if found == nil, opening == nil { return nil }
        let kept = tokens.indices.filter { $0 >= start && !(found?.range.contains($0) ?? false) }
        var words = kept.map { tokens[$0] }[...]
        while let first = words.first, ["to", "that", "about", "for"].contains(first.word) {
            words = words.dropFirst()
        }
        // "In 2 days at 9 am" and "at 9 on Friday" say more than one part can hold, so ask.
        let isPartial = when(in: Array(words), from: 0) != nil || words.contains { Self.dates.contains($0.word) }
        let text = words.map(\.text).joined(separator: " ")
        guard !text.isEmpty else { return nil }
        var issues: [ParseIssue] = []
        let when = isPartial ? nil : found?.when
        switch when {
        case nil: issues.append(.missingTime)
        case .at(let time, _) where time.period == nil && (1...12).contains(time.hour): issues.append(.ambiguousTime)
        default: break
        }
        return (.remind(Reminder(text: text, when: when)), issues)
    }

    private static let dates: Set = [
        "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "week", "weekend", "month",
    ]

    private func when(in tokens: [Token], from start: Int) -> (when: Reminder.When, range: Range<Int>)? {
        for index in tokens.indices where index >= start {
            switch tokens[index].word {
            case "every":
                if let result = every(tokens, at: index) { return result }
            case "in", "after":
                if let (span, _, end) = scanner.duration(tokens, at: index + 1), span.baseValue > 0 {
                    return (.after(span), index..<end)
                }
                // "In twenty", and nothing after it, is always minutes.
                if tokens[index].word == "in", let number = NumberReader.read(tokens, at: index + 1), number.end == tokens.count,
                    (1...120).contains(number.value)
                {
                    return (.after(TimeSpan(number.value, .minutes)), index..<number.end)
                }
            case "at", "for":
                if let result = clock(tokens, at: index + 1) { return (result.when, index..<result.end) }
            case "tomorrow":
                // "Tomorrow at nine", or "tomorrow morning at nine".
                let isPartOfDay = index + 1 < tokens.count && Self.partsOfDay[tokens[index + 1].word] != nil
                let next = index + (isPartOfDay ? 2 : 1)
                guard next < tokens.count, tokens[next].word == "at", let result = clock(tokens, at: next + 1),
                    case .at(let time, _) = result.when
                else { continue }
                let period = isPartOfDay ? Self.partsOfDay[tokens[index + 1].word] : nil
                let settled = ClockTime(hour: time.hour, minute: time.minute, period: time.period ?? (time.hour <= 12 ? period : nil))
                return (.at(settled, day: .tomorrow), index..<result.end)
            default: break
            }
        }
        return nil
    }

    /// "Every thirty minutes, six times" and "every half hour for three hours".
    private func every(_ tokens: [Token], at index: Int) -> (Reminder.When, Range<Int>)? {
        let interval: (TimeSpan, end: Int)
        if let (span, _, end) = scanner.duration(tokens, at: index + 1) {
            interval = (span, end)
        } else if index + 1 < tokens.count, let unit = UnitReader.time(tokens[index + 1]) {
            interval = (TimeSpan(1, unit), index + 2)
        } else {
            return nil
        }
        guard interval.0.baseValue > 0 else { return nil }
        var end = interval.end
        if end < tokens.count, tokens[end].word == "for" { end += 1 }
        if end > interval.end, let (total, _, last) = scanner.duration(tokens, at: end) {
            let times = Int(exactly: (total / interval.0).rounded(.down)) ?? 0
            return (.every(interval.0, times: max(times, 1)), index..<last)
        }
        if let number = NumberReader.read(tokens, at: end), number.end < tokens.count,
            UnitReader.count(tokens[number.end]) == .times, let times = Int(exactly: number.value), times > 0
        {
            return (.every(interval.0, times: times), index..<number.end + 1)
        }
        if end < tokens.count, tokens[end].word == "twice" {
            return (.every(interval.0, times: 2), index..<end + 1)
        }
        return (.every(interval.0, times: nil), index..<interval.end)
    }

    private static let partsOfDay: [String: ClockTime.Period] = [
        "morning": .am, "afternoon": .pm, "evening": .pm, "night": .pm, "tonight": .pm,
    ]

    /// "Nine", "9:30 pm", "nine thirty tomorrow morning", "15:30" or "noon".
    private func clock(_ tokens: [Token], at start: Int) -> (when: Reminder.When, end: Int)? {
        func word(_ index: Int) -> String { index < tokens.count ? tokens[index].word : "" }
        guard start < tokens.count else { return nil }
        var end = start + 1
        var (hour, minute) = (0, 0)
        var period: ClockTime.Period?
        if case .ratio(let h, let m) = tokens[start].kind {
            (hour, minute) = (Int(exactly: h) ?? -1, Int(exactly: m) ?? -1)
        } else if word(start) == "noon" {
            (hour, period) = (12, .pm)
        } else if word(start) == "midnight" {
            (hour, period) = (12, .am)
        } else if let number = NumberReader.read(tokens[start...start].map { $0 }, at: 0) {
            hour = Int(exactly: number.value) ?? -1
            if word(end) == "oh", let digit = NumberReader.read(tokens, at: end + 1), digit.value < 10 {
                (minute, end) = (Int(digit.value), digit.end)
            } else if let more = NumberReader.read(tokens, at: end), (10..<60).contains(more.value) {
                (minute, end) = (Int(exactly: more.value) ?? -1, more.end)
            } else if ["o'clock", "oclock"].contains(word(end)) {
                end += 1
            }
        } else {
            return nil
        }
        guard (0...23).contains(hour), (0...59).contains(minute), UnitReader.time(tokens[min(end, tokens.count - 1)]) == nil
        else { return nil }

        if ["am", "pm"].contains(word(end)) {
            period = ClockTime.Period(rawValue: word(end))
            end += 1
        } else if ["a", "p"].contains(word(end)), word(end + 1) == "m" {
            period = word(end) == "a" ? .am : .pm
            end += 2
        }
        var day: Reminder.Day?
        while end < tokens.count {
            if word(end) == "tomorrow" {
                (day, end) = (.tomorrow, end + 1)
            } else if ["today", "tonight"].contains(word(end)) {
                day = .today
                if word(end) == "tonight" { period = period ?? .pm }
                end += 1
            } else if ["in", "at", "the", "this"].contains(word(end)),
                let next = [end + 1, end + 2].first(where: { Self.partsOfDay[word($0)] != nil })
            {
                (period, end) = (period ?? Self.partsOfDay[word(next)], next + 1)
            } else if let part = Self.partsOfDay[word(end)] {
                (period, end) = (period ?? part, end + 1)
            } else {
                break
            }
        }
        if hour == 0 || hour > 12 { period = nil }
        return (.at(ClockTime(hour: hour, minute: minute, period: period), day: day), end)
    }
}
