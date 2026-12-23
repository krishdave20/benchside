import Foundation

/// A day on the calendar, with no time and no time zone. A `Date` is a moment, so it could turn
/// into the day before when the phone travels. A label cannot.
struct CalendarDay: Hashable, Codable, Comparable, Sendable {
    struct NotADay: Error {}

    let year: Int
    let month: Int
    let day: Int

    /// Nil for a day that does not exist, such as 30 February.
    init?(year: Int, month: Int, day: Int) {
        let calendar = Self.calendar(.gmt)
        guard DateComponents(calendar: calendar, year: year, month: month, day: day).isValidDate else { return nil }
        self.year = year
        self.month = month
        self.day = day
    }

    init(_ date: Date, in zone: TimeZone = .current) {
        let parts = Self.calendar(zone).dateComponents([.year, .month, .day], from: date)
        year = parts.year ?? 1
        month = parts.month ?? 1
        day = parts.day ?? 1
    }

    /// Goes through the same check, so a damaged file cannot bring back a day that never was.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let day = CalendarDay(
            year: try values.decode(Int.self, forKey: .year), month: try values.decode(Int.self, forKey: .month),
            day: try values.decode(Int.self, forKey: .day))
        guard let day else { throw NotADay() }
        self = day
    }

    static var today: CalendarDay { CalendarDay(.now) }

    /// Noon of that day, for a date picker or for writing it out. Noon is never skipped by a
    /// clock change.
    func date(in zone: TimeZone = .current) -> Date {
        Self.calendar(zone).date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? .distantPast
    }

    static func < (a: CalendarDay, b: CalendarDay) -> Bool { (a.year, a.month, a.day) < (b.year, b.month, b.day) }

    /// Always the same calendar in the file, whichever one the phone shows.
    private static func calendar(_ zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }
}
