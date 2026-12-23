import Foundation

/// Which number of a date comes first.
enum DayOrder: String, CaseIterable, Hashable, Sendable {
    case dayFirst, monthFirst, yearFirst
}

/// A date in pasted text. 03/04/26 is three different days, so it stays a question until the person
/// says which number comes first.
enum PastedDay: Hashable, Sendable {
    case none
    /// `hasMore` is true if there was a time after it, which the app has no place for.
    case day(CalendarDay, hasMore: Bool)
    /// Every day it could be.
    case unclear([DayOrder: CalendarDay])
    /// Not a date, or one without a day, such as "June 2027".
    case text

    init(_ cell: String, order: DayOrder? = nil) {
        guard let cell = cell.nilIfBlank else { self = .none; return }
        var text = cell
        var hasMore = false
        if let time = cell.firstMatch(of: /,?\s+(?:at\s+)?\d{1,2}:\d{2}.*$/) {
            text.removeSubrange(time.range)
            hasMore = true
        }
        if let day = Self.named(text) { self = .day(day, hasMore: hasMore); return }
        guard let match = text.wholeMatch(of: /(\d{1,4})([\/.\-])(\d{1,2})\2(\d{1,4})/),
            let a = Int(match.1), let b = Int(match.3), let c = Int(match.4)
        else { self = .text; return }
        var days: [DayOrder: CalendarDay] = [:]
        if match.1.count == 4 {
            // Nobody writes the year, the day and then the month.
            days[.yearFirst] = CalendarDay(year: a, month: b, day: c)
        } else if match.1.count <= 2, let year = Self.year(match.4) {
            days[.dayFirst] = CalendarDay(year: year, month: b, day: a)
            days[.monthFirst] = CalendarDay(year: year, month: a, day: b)
            if match.1.count == 2, match.4.count == 2 { days[.yearFirst] = CalendarDay(year: 2000 + a, month: b, day: c) }
        }
        let different = Set(days.values)
        if different.count == 1, let day = different.first {
            self = .day(day, hasMore: hasMore)
        } else if let order, let day = days[order] {
            self = .day(day, hasMore: hasMore)
        } else {
            self = different.isEmpty ? .text : .unclear(days)
        }
    }

    private static func year(_ text: Substring) -> Int? {
        guard text.count == 2 || text.count == 4 else { return nil }
        return Int(text).map { text.count == 2 ? 2000 + $0 : $0 }
    }

    private static let months = [
        "january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december",
    ]

    /// "3 Apr 2026", "3-Apr-26" and "April 3, 2026". The month is in letters, so there is one way to read it.
    private static func named(_ text: String) -> CalendarDay? {
        let day: Substring, month: Substring, year: Substring
        if let match = text.wholeMatch(of: /(\d{1,2})(?:st|nd|rd|th)?[\s\-.]+([A-Za-z]{3,9})\.?,?[\s\-]+(\d{4}|\d{2})/) {
            (day, month, year) = (match.1, match.2, match.3)
        } else if let match = text.wholeMatch(of: /([A-Za-z]{3,9})\.?\s+(\d{1,2})(?:st|nd|rd|th)?,?\s+(\d{4})/) {
            (day, month, year) = (match.2, match.1, match.3)
        } else {
            return nil
        }
        let name = month.lowercased()
        let found = months.firstIndex { $0.hasPrefix(name) } ?? (name == "sept" ? 8 : nil)
        guard let found, let day = Int(day), let year = Self.year(year) else { return nil }
        return CalendarDay(year: year, month: found + 1, day: day)
    }
}
