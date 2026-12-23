import Foundation

/// A bottle that is being typed in. No views, so tests reach it.
struct StockDraft: Equatable {
    enum Problem: Error, Hashable {
        case noName, unreadable, notPositive, overOneHundredPercent
        /// Nothing would tell this bottle from one that is already saved.
        case twin
        case madeInTheFuture
    }

    var name = ""
    /// Blank if the label gives no concentration.
    var number = ""
    var unit = LabelConcentration.Unit.milligramsPerMilliliter
    var note = ""
    var place = Place()
    /// Starts as today for a new bottle. An old one without a date stays without.
    var made: CalendarDay?
    var initials = ""
    /// Never filled in for the person.
    var expires: CalendarDay?
    /// Set while changing a bottle that is already saved.
    private(set) var id: UUID?
    private var savedDay: CalendarDay?

    init(
        name: String = "", number: String = "", unit: LabelConcentration.Unit? = nil, made: CalendarDay? = .today,
        initials: String? = nil
    ) {
        self.name = name
        self.number = number
        self.made = made
        self.initials = initials ?? ""
        if let unit { self.unit = unit }
    }

    init(_ stock: Stock, locale: Locale = .autoupdatingCurrent) {
        name = stock.name
        if let concentration = stock.concentration {
            number = NumberEntry.text(concentration.number, locale: locale)
            unit = concentration.unit
        }
        note = stock.note ?? ""
        place = stock.place
        made = stock.made
        initials = stock.initials ?? ""
        expires = stock.expires
        id = stock.id
        savedDay = stock.made
    }

    /// The last day that can be picked. After a flight west, a day that is already saved can be
    /// tomorrow here, and it still has to be allowed.
    func lastDay(today: CalendarDay = .today) -> CalendarDay { max(today, savedDay ?? today) }

    func stock(among others: [Stock], locale: Locale = .autoupdatingCurrent, today: CalendarDay = .today) throws -> Stock {
        guard let name = name.nilIfBlank else { throw Problem.noName }
        let concentration = try number.nilIfBlank.map { try strength($0, locale) }
        if let made, made > lastDay(today: today) { throw Problem.madeInTheFuture }
        var stock = Stock(
            id: id ?? UUID(), name: name, concentration: concentration, note: note.nilIfBlank, location: place.location,
            spot: place.location == nil ? nil : place.spot, made: made, initials: initials.nilIfBlank,
            expires: expires)
        // What the form does not show stays as it is on the shelf now.
        let old = others.first { $0.id == stock.id }
        stock.thaws = old?.thaws
        stock.thawLimit = old?.thawLimit
        guard !others.contains(where: { $0.id != stock.id && $0.looksLike(stock) }) else { throw Problem.twin }
        return stock
    }

    private func strength(_ typed: String, _ locale: Locale) throws -> LabelConcentration {
        guard let number = NumberEntry.read(typed, locale: locale) else { throw Problem.unreadable }
        do {
            return try LabelConcentration(number, unit)
        } catch LabelConcentration.Problem.overOneHundredPercent {
            throw Problem.overOneHundredPercent
        } catch {
            throw Problem.notPositive
        }
    }
}
