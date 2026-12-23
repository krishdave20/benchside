import Foundation

/// Filling in a concentration from a saved bottle. The form names a bottle only while its number
/// and unit are exactly the ones on that bottle.
extension CalculatorForm {
    var bottle: Stock? { entries.bottle }

    private var stockLine: FormLine? { lines.first { $0.field == calculator.stockField } }

    /// Nil if this calculator does not take that kind of concentration. The antibiotic one needs
    /// a mass, and a bottle marked 1000X does not say one. A bottle with no concentration fits none.
    private func unit(for stock: Stock) -> UnitChoice? {
        stockLine?.units.first { $0.symbol == stock.concentration?.unit.rawValue }
    }

    func canUse(_ stock: Stock) -> Bool { unit(for: stock) != nil }

    @discardableResult
    mutating func use(_ stock: Stock, locale: Locale = .autoupdatingCurrent) -> Bool {
        guard let line = stockLine, let unit = unit(for: stock), let concentration = stock.concentration else { return false }
        setUnit(unit, for: line)
        setText(NumberEntry.text(concentration.number, locale: locale), for: line.field)
        entries.bottle = stock
        return true
    }

    /// Bottles this calculator can start from. A digest starts from DNA in ng/µL, so it lists no others.
    func usable(_ stocks: [Stock]) -> [Stock] { stocks.filter(canUse) }

    // MARK: Enzymes

    /// Bottles marked in units per volume, for the enzymes in a digest.
    func enzymes(among stocks: [Stock]) -> [Stock] {
        guard let line = enzymeLine else { return [] }
        return stocks.filter { stock in line.units.contains { $0.symbol == stock.concentration?.unit.rawValue } }
    }

    /// Fills in the name and the units per volume, as if they were typed. They can be changed after.
    mutating func use(_ stock: Stock, row: Int, locale: Locale = .autoupdatingCurrent) {
        guard let line = enzymeLine, let concentration = stock.concentration,
            let unit = line.units.first(where: { $0.symbol == concentration.unit.rawValue })
        else { return }
        rename(row: row, to: stock.name)
        setUnit(unit, for: line, row: row)
        setText(NumberEntry.text(concentration.number, locale: locale), for: line.field, row: row)
    }

    private var enzymeLine: FormLine? {
        calculator == .digest ? calculator.rowLines.first { $0.field == .stockConcentration } : nil
    }

    /// Takes the bottle's number out with it.
    mutating func putBottleBack() {
        guard entries.bottle != nil, let field = calculator.stockField else { return }
        entries.bottle = nil
        entries.text[field.rawValue] = ""
    }

    /// Fills in last time's numbers. If the bottle has since been changed or deleted, its old
    /// concentration stays out.
    mutating func refill(from last: Entries, bottles: [Stock]) {
        entries = last
        restoreUnits(from: last)
        guard let old = last.bottle else { return }
        if let now = bottles.first(where: { $0.id == old.id }), now.name == old.name, now.concentration == old.concentration {
            entries.bottle = now
        } else {
            putBottleBack()
        }
    }

    /// Makes a change, and lets go of the bottle if the number or unit is no longer the bottle's.
    mutating func putBottleBackIfChanged(_ change: (inout CalculatorForm) -> Void) {
        let before = stockEntry
        change(&self)
        if stockEntry != before { entries.bottle = nil }
    }

    private var stockEntry: [String?] { [stockLine.map { text($0.field) }, stockLine.flatMap(unit)?.symbol] }

    /// The name shown with the answer, if it has one.
    var reagent: String? { calculator == .antibiotic ? entries.choice : bottle?.name }

    /// The answer as the Notebook keeps it, with the bottle it came from.
    func logged(_ outcome: Outcome) -> LoggedCalculation? {
        guard case .done(let record) = outcome else { return nil }
        return LoggedCalculation(record, reagent: reagent, bottle: bottle.map { .init(id: $0.id, name: $0.name) })
    }

    func namingBottle(in record: CalculationRecord) -> CalculationRecord {
        guard let bottle, let field = calculator.stockField else { return record }
        return record.naming(source: Copy.text("stock.source", StockText().label(bottle)), of: field)
    }
}
