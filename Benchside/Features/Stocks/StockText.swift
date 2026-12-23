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

    /// "kanamycin, 50 mg/mL, Box A, Freezer 2, made Dec 21, 2026, AT, second prep"
    func label(_ stock: Stock, spoken: Bool = false) -> String { "\(stock.name), \(detail(stock, spoken: spoken))" }

    /// What tells it apart once the name is known.
    func detail(_ stock: Stock, spoken: Bool = false) -> String {
        [
            concentration(stock.concentration, spoken: spoken), places.label(stock.location),
            made(stock, spoken: spoken), stock.note,
        ].compactMap(\.self).joined(separator: ", ")
    }

    /// "made Dec 21, 2026, AT". Nil if the label says neither.
    func made(_ stock: Stock, spoken: Bool = false) -> String? {
        let day = stock.made.map { Copy.text("stock.made.on", self.day($0, spoken: spoken)) }
        let parts = [day, stock.initials].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    func day(_ day: CalendarDay, spoken: Bool = false) -> String {
        day.date().formatted(.dateTime.year().month(spoken ? .wide : .abbreviated).day())
    }

    func problem(_ problem: StockDraft.Problem) -> String {
        switch problem {
        case .noName: Copy.text("stock.problem.noName")
        case .noNumber: Copy.text("stock.problem.noNumber")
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
