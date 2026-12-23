import Foundation

/// Drafts that start out filled in, from something the person wrote or measured. Whatever nobody
/// said stays blank.
extension StockDraft {
    /// "10X TBE" gives the name TBE and 10X, because the strength is written in the name.
    init(called words: String, initials: String?) {
        let units = PastedAmount.Units(allowed: PasteKind.stocks.units)
        if let split = PastedAmount.split(name: words, units: units), case .read(let number, let symbol, _) = split.amount, number > 0,
            let unit = LabelConcentration.Unit(rawValue: symbol) {
            self.init(name: split.name, number: NumberEntry.text(number), unit: unit, initials: initials)
            note = split.note ?? ""
        } else {
            self.init(name: words, initials: initials)
        }
    }

    /// The bottle that comes after an old one, with the same label and in the same place. The note,
    /// the expiry date and the thaws belong to the old bottle.
    init(after old: Stock, called name: String, at place: Place, initials: String?) {
        self.init(name: name, initials: initials)
        if let concentration = old.concentration {
            number = NumberEntry.text(concentration.number)
            unit = concentration.unit
        }
        self.place = place
    }
}

extension LocationBook {
    /// Where the bottle after an old one goes. Its spot, if that is empty by now, or else the same
    /// location without a spot.
    func placeAfter(_ old: Place) -> Place {
        guard list[old.location] != nil else { return Place() }
        return list.spot(of: old) != nil && occupant(of: old, besides: nil) == nil ? old : Place(old.location)
    }
}

extension CalculatorForm {
    /// The tube a dilution was made in. Nil for the other calculators.
    func madeBottle(initials: String?) -> StockDraft? {
        guard calculator == .dilution, let line = lines.first(where: { $0.field == .targetConcentration }),
            let unit = unit(line).flatMap({ LabelConcentration.Unit(rawValue: $0.symbol) })
        else { return nil }
        // "10X TBE" diluted is still TBE, and no longer 10X.
        let name = bottle.map { StockDraft(called: $0.name, initials: nil).name } ?? ""
        return StockDraft(name: name, number: text(line.field), unit: unit, initials: initials)
    }
}
