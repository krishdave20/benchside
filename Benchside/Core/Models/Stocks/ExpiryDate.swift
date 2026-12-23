import Foundation

/// Where an expiry date is from today. It is only about the calendar. Whether the reagent still
/// works is not something the app can know, so nothing here says so.
enum ExpiryDate: Hashable, Sendable {
    case later, passed
    /// 0 is today.
    case near(days: Int)

    /// The date is shown in lists from this many days before.
    static let nearDays = 30

    init(_ day: CalendarDay, today: CalendarDay = .today) {
        let days = today.days(until: day)
        self = days < 0 ? .passed : days > Self.nearDays ? .later : .near(days: days)
    }
}

extension CalendarDay {
    /// Counted in whole days, so a clock change does not matter.
    func days(until other: CalendarDay) -> Int {
        Int((other.date(in: .gmt).timeIntervalSince(date(in: .gmt)) / 86_400).rounded())
    }
}
