import Foundation

/// Reads the day something was made: "yesterday", "on Monday", "December 3rd" or "last week".
/// Everything counts back from today, because nothing was made in the future.
struct DayReader: Sendable {
    let today: CalendarDay
    /// 1 is Sunday, the way `Calendar` counts. Decides where "last week" starts.
    let firstWeekday: Int

    private static let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
    private static let months = [
        "january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november",
        "december",
    ]
    private static let ordinals = [
        "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth", "eleventh",
        "twelfth", "thirteenth", "fourteenth", "fifteenth", "sixteenth", "seventeenth", "eighteenth", "nineteenth",
        "twentieth",
    ]

    /// The first day or range of days in `tokens`, and which tokens said it.
    func read(_ tokens: [Token]) -> (detail: ThingRequest.Detail, range: Range<Int>)? {
        for index in tokens.indices {
            if let (days, end) = between(tokens, at: index) { return (.days(days), index..<end) }
            guard let (detail, end) = read(tokens, at: index) else { continue }
            var start = index
            while start > 0, ["on", "from", "the", "made", "since"].contains(tokens[start - 1].word) { start -= 1 }
            return (detail, start..<end)
        }
        return nil
    }

    /// "Between Monday and Wednesday" and "from December 1 to December 5".
    private func between(_ tokens: [Token], at index: Int) -> (ClosedRange<CalendarDay>, end: Int)? {
        guard ["between", "from"].contains(tokens[index].word), index + 1 < tokens.count,
            case (.day(let first), let middle)? = read(tokens, at: index + 1), middle + 1 < tokens.count,
            ["and", "to", "through", "until", "till"].contains(tokens[middle].word),
            case (.day(let last), let end)? = read(tokens, at: middle + 1)
        else { return nil }
        if first <= last { return (first...last, end) }
        // Said on a Wednesday, "Monday to Wednesday" ends today, not a week ago.
        let later = last.adding(7)
        return first <= later && later <= today ? (first...later, end) : nil
    }

    /// "In December", up to today. With no year it is the last one that has begun. The word in
    /// front is needed, because "may" and "march" have other meanings.
    private func month(_ tokens: [Token], at index: Int) -> (ThingRequest.Detail, end: Int)? {
        guard ["in", "during"].contains(tokens[index].word), index + 1 < tokens.count,
            let number = Self.months.firstIndex(of: tokens[index + 1].word).map({ $0 + 1 })
        else { return nil }
        let year = today.month >= number ? today.year : today.year - 1
        return month(number, year).map { (.days($0), index + 2) }
    }

    private func month(_ month: Int, _ year: Int) -> ClosedRange<CalendarDay>? {
        guard let first = CalendarDay(year: year, month: month, day: 1),
            let next = CalendarDay(year: month == 12 ? year + 1 : year, month: month == 12 ? 1 : month + 1, day: 1)
        else { return nil }
        return first...max(first, min(next.adding(-1), today))
    }

    private func read(_ tokens: [Token], at index: Int) -> (ThingRequest.Detail, end: Int)? {
        func word(_ index: Int) -> String { index < tokens.count ? tokens[index].word : "" }
        switch word(index) {
        case "today": return (.day(today), index + 1)
        case "yesterday": return (.day(today.adding(-1)), index + 1)
        case "last" where word(index + 1) == "week": return (.days(week(-1)), index + 2)
        case "this" where word(index + 1) == "week": return (.days(week(0).lowerBound...today), index + 2)
        case "last" where word(index + 1) == "month":
            let isJanuary = today.month == 1
            return month(isJanuary ? 12 : today.month - 1, isJanuary ? today.year - 1 : today.year).map { (.days($0), index + 2) }
        case "this" where word(index + 1) == "month": return month(today.month, today.year).map { (.days($0), index + 2) }
        case "in", "during": return month(tokens, at: index)
        default: break
        }
        let start = ["last", "this"].contains(word(index)) ? index + 1 : index
        if let weekday = Self.weekdays.firstIndex(of: word(start)) {
            // On a Monday, "on Monday" means a week ago. Today would be called "today".
            let back = (today.weekday - (weekday + 1) + 7) % 7
            return (.day(today.adding(back == 0 ? -7 : -back)), start + 1)
        }
        if let month = Self.months.firstIndex(of: word(index)), let (day, end) = dayOfMonth(tokens, at: index + 1) {
            return date(tokens, month: month + 1, day: day, end: end)
        }
        if let (day, end) = dayOfMonth(tokens, at: index) {
            let next = word(end) == "of" ? end + 1 : end
            if let month = Self.months.firstIndex(of: word(next)) {
                return date(tokens, month: month + 1, day: day, end: next + 1)
            }
        }
        return nil
    }

    /// With no year it is the last time that date came round. The read-back says the year.
    private func date(_ tokens: [Token], month: Int, day: Int, end: Int) -> (ThingRequest.Detail, end: Int)? {
        if end < tokens.count, case .number(let year) = tokens[end].kind, (2000...2100).contains(year),
            let said = CalendarDay(year: Int(year), month: month, day: day)
        {
            return (.day(said), end + 1)
        }
        // Eight years always hold a 29 February.
        let latest = (0...8).lazy.compactMap { CalendarDay(year: today.year - $0, month: month, day: day) }.first { $0 <= today }
        return latest.map { (.day($0), end) }
    }

    /// "3rd", "3", "third" or "twenty third".
    private func dayOfMonth(_ tokens: [Token], at index: Int) -> (Int, end: Int)? {
        guard index < tokens.count else { return nil }
        let word = tokens[index].word
        let next = index + 1 < tokens.count ? tokens[index + 1].word : ""
        if let day = Self.ordinals.firstIndex(of: word) { return (day + 1, index + 1) }
        if word == "thirtieth" { return (30, index + 1) }
        if let tens = ["twenty": 20, "thirty": 30][word], let ones = Self.ordinals.prefix(9).firstIndex(of: next) {
            return (tens + ones + 1, index + 2)
        }
        guard let number = NumberReader.read(tokens, at: index), let day = Int(exactly: number.value), (1...31).contains(day)
        else { return nil }
        let hasEnding = number.end < tokens.count && ["st", "nd", "rd", "th"].contains(tokens[number.end].word)
        return (day, number.end + (hasEnding ? 1 : 0))
    }

    private func week(_ offset: Int) -> ClosedRange<CalendarDay> {
        let start = today.adding(-((today.weekday - firstWeekday + 7) % 7) + 7 * offset)
        return start...start.adding(6)
    }
}

extension CalendarDay {
    /// 1 is Sunday.
    var weekday: Int { Self.days.component(.weekday, from: date(in: .gmt)) }

    func adding(_ days: Int) -> CalendarDay {
        CalendarDay(Self.days.date(byAdding: .day, value: days, to: date(in: .gmt)) ?? date(in: .gmt), in: .gmt)
    }

    private static let days: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()
}
