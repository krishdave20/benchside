import Foundation

/// Words for a saved bottle.
struct StockText {
    var quantities = QuantityText()

    /// The concentration as the label says it, never changed to another unit.
    func concentration(_ concentration: LabelConcentration, spoken: Bool = false) -> String {
        quantities.with(
            unit: concentration.unit.rawValue, quantities.number(concentration.number, 15), spoken: spoken)
    }

    /// "kanamycin, 50 mg/mL, freezer 2"
    func label(_ stock: Stock, spoken: Bool = false) -> String {
        [stock.name, concentration(stock.concentration, spoken: spoken), stock.note]
            .compactMap(\.self).joined(separator: ", ")
    }

    /// What tells it apart once the name is known.
    func detail(_ stock: Stock, spoken: Bool = false) -> String {
        [concentration(stock.concentration, spoken: spoken), stock.note].compactMap(\.self).joined(separator: ", ")
    }

    func problem(_ problem: StockDraft.Problem) -> String {
        switch problem {
        case .noName: Copy.text("stock.problem.noName")
        case .noNumber: Copy.text("stock.problem.noNumber")
        case .unreadable: Copy.text("stock.problem.unreadable")
        case .notPositive: Copy.text("stock.problem.notPositive")
        case .overOneHundredPercent: Copy.text("stock.problem.overOneHundredPercent")
        case .twin: Copy.text("stock.problem.twin")
        }
    }

    func notice(_ notice: ItemKeeper<Stock>.Notice) -> String {
        switch notice {
        case .notSaved: Copy.text("stock.notice.notSaved")
        case .unreadable(let count): Copy.text("stock.notice.unreadable", String(count))
        }
    }
}
