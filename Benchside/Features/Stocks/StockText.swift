import Foundation

/// Words for a saved bottle.
struct StockText {
    var quantities = QuantityText()
    /// Needed to name a location. Without it, words for a bottle leave the location out.
    var places = LocationList()

    /// The concentration as the label says it, never changed to another unit.
    func concentration(_ concentration: LabelConcentration, spoken: Bool = false) -> String {
        quantities.with(
            unit: concentration.unit.rawValue, quantities.number(concentration.number, 15), spoken: spoken)
    }

    /// The same for a bottle. Nil if its label gives none.
    func strength(_ stock: Stock, spoken: Bool = false) -> String? { stock.concentration.map { concentration($0, spoken: spoken) } }

    /// "kanamycin, 50 mg/mL, Box A, Freezer 2, made Dec 21, 2026, AT, second prep"
    func label(_ stock: Stock, spoken: Bool = false) -> String {
        [stock.name, detail(stock, spoken: spoken).nilIfBlank].compactMap(\.self).joined(separator: ", ")
    }

    /// What tells it apart once the name is known.
    func detail(_ stock: Stock, spoken: Bool = false) -> String {
        [
            strength(stock, spoken: spoken), places.label(stock.place),
            made(stock, spoken: spoken), stock.expires.map { expiry($0, spoken: spoken) }, stock.note,
        ].compactMap(\.self).joined(separator: ", ")
    }

    /// "made Dec 21, 2026, AT". Nil if the label says neither.
    func made(_ stock: Stock, spoken: Bool = false) -> String? {
        let day = stock.made.map { Copy.text("stock.made.on", self.day($0, spoken: spoken)) }
        let parts = [day, stock.initials].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    /// "expiry date Dec 21, 2026"
    func expiry(_ day: CalendarDay, spoken: Bool = false) -> String { Copy.text("expiry.on", self.day(day, spoken: spoken)) }

    /// The line in a list. Nil while the date is far off. It says where the date is on the calendar,
    /// and nothing about what is in the bottle.
    func nearExpiry(_ day: CalendarDay?, today: CalendarDay = .today, spoken: Bool = false) -> String? {
        guard let day else { return nil }
        let words = self.day(day, spoken: spoken)
        return switch ExpiryDate(day, today: today) {
        case .later: nil
        case .passed: Copy.text("expiry.was", words)
        case .near(days: 0): Copy.text("expiry.today", words)
        case .near(days: 1): Copy.text("expiry.tomorrow", words)
        case .near(let days): Copy.text("expiry.in", words, String(days))
        }
    }

    func day(_ day: CalendarDay, spoken: Bool = false) -> String {
        day.date().formatted(.dateTime.year().month(spoken ? .wide : .abbreviated).day())
    }

    func problem(_ problem: StockDraft.Problem) -> String {
        switch problem {
        case .noName: Copy.text("stock.problem.noName")
        case .unreadable: Copy.text("stock.problem.unreadable")
        case .notPositive: Copy.text("stock.problem.notPositive")
        case .overOneHundredPercent: Copy.text("stock.problem.overOneHundredPercent")
        case .twin: Copy.text("stock.problem.twin")
        case .madeInTheFuture: Copy.text("stock.problem.madeInTheFuture")
        }
    }

    func notice(_ notice: ItemKeeper<Stock>.Notice) -> String {
        switch notice {
        case .notSaved: Copy.text("stock.notice.notSaved")
        case .unreadable(let count): Copy.text("stock.notice.unreadable", String(count))
        }
    }
}
