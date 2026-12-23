/// Freeze and thaw, counted by the person. The app knows how often and when. It does not know if a
/// reagent still works, so nothing here says so.
extension Stock {
    var thawCount: Int { thaws?.count ?? 0 }

    var lastThaw: CalendarDay? { thaws?.max() }

    /// The person's own limit. A damaged file could hold a zero, which would be reached at once.
    var ownThawLimit: Int? { thawLimit.flatMap { $0 > 0 ? $0 : nil } }

    var isAtThawLimit: Bool { ownThawLimit.map { thawCount >= $0 } ?? false }

    func thawed(on day: CalendarDay) -> Stock {
        var stock = self
        stock.thaws = ((thaws ?? []) + [day]).sorted()
        return stock
    }

    /// Takes out one thaw of that day, for a tap too many. Nil when none are left, like a bottle
    /// that was never counted.
    func withoutThaw(on day: CalendarDay) -> Stock {
        var stock = self
        var days = thaws ?? []
        if let index = days.lastIndex(of: day) { days.remove(at: index) }
        stock.thaws = days.isEmpty ? nil : days
        return stock
    }
}
