import Foundation

/// A bottle that is being typed in. No views, so tests reach it.
struct StockDraft: Equatable {
    enum Problem: Error, Hashable {
        case noName, noNumber, unreadable, notPositive, overOneHundredPercent
        /// Nothing would tell this bottle from one that is already saved.
        case twin
    }

    var name = ""
    var number = ""
    var unit = LabelConcentration.Unit.milligramsPerMilliliter
    var note = ""
    /// Set while changing a bottle that is already saved.
    private(set) var id: UUID?

    init(name: String = "", number: String = "", unit: LabelConcentration.Unit? = nil) {
        self.name = name
        self.number = number
        if let unit { self.unit = unit }
    }

    init(_ stock: Stock, locale: Locale = .autoupdatingCurrent) {
        name = stock.name
        number = NumberEntry.text(stock.concentration.number, locale: locale)
        unit = stock.concentration.unit
        note = stock.note ?? ""
        id = stock.id
    }

    func stock(among others: [Stock], locale: Locale = .autoupdatingCurrent) throws -> Stock {
        guard let name = name.nilIfBlank else { throw Problem.noName }
        guard let typed = number.nilIfBlank else { throw Problem.noNumber }
        guard let number = NumberEntry.read(typed, locale: locale) else { throw Problem.unreadable }
        let concentration: LabelConcentration
        do {
            concentration = try LabelConcentration(number, unit)
        } catch LabelConcentration.Problem.overOneHundredPercent {
            throw Problem.overOneHundredPercent
        } catch {
            throw Problem.notPositive
        }
        let stock = Stock(id: id ?? UUID(), name: name, concentration: concentration, note: note.nilIfBlank)
        guard !others.contains(where: { $0.id != stock.id && $0.looksLike(stock) }) else { throw Problem.twin }
        return stock
    }
}
