import Foundation

extension PastePlan {
    static func stocks(_ sheet: PasteSheet, _ shelf: PasteShelf, _ places: inout PastePlaces) -> [Item] {
        var kept: [Stock] = []
        var used: Set<Place> = shelf.filled.union(shelf.stocks.filter { $0.spot != nil }.map(\.place))
        return sheet.table.rows.map { row in
            var (name, amount, more) = nameAndAmount(sheet, row)
            if row.isHeading { (amount, more) = (.none, nil) }
            var item = Item(id: row.id, name: name ?? "")
            // Read before anything is made for it, because a skipped row must not make a location.
            let wasSkipped = sheet.skips[row.id] == true
            var notes = [more].compactMap(\.self) + sheet.extras(row)
            if case .read(_, _, let rest?) = amount { notes.append(rest) }

            let made = day(sheet, row, .made, last: shelf.today)
            let expires = day(sheet, row, .expires)
            notes += [made.note, expires.note].compactMap(\.self)
            item.notices += [made.notice, expires.notice].compactMap(\.self)

            let (place, placeNotes, placeNotices) = wasSkipped ? (Place(), [], []) : Self.place(sheet, row, shelf, &places, used: used)
            notes += placeNotes
            item.notices += placeNotices
            let others = [PasteField.location, .spot, .made, .expires, .initials].compactMap { sheet.labeled(row, $0) }
            item.rest = notes + others.filter { !notes.contains($0) }

            guard let name else { item.need = .name; item.isSkipped = wasSkipped; return item }
            var label: LabelConcentration?
            if amount == .none {
                // Media and ethanol have none. It is said, because it can also be a forgotten cell.
                item.notices.append(.noStrength)
            } else {
                item.need = need(amount)
                guard item.need == nil, case .read(let number, let symbol, _) = amount, let unit = LabelConcentration.Unit(rawValue: symbol) else {
                    item.isSkipped = isSkipped(sheet, row.id, usually: row.isHeading)
                    return item
                }
                do { label = try LabelConcentration(number, unit) } catch {
                    item.need = error as? LabelConcentration.Problem == .overOneHundredPercent ? .overOneHundredPercent : .notPositive
                    item.isSkipped = wasSkipped
                    return item
                }
            }
            let stock = Stock(
                name: name, concentration: label, note: notes.isEmpty ? nil : notes.joined(separator: "; "), location: place.location,
                spot: place.spot, made: made.day, initials: sheet.line(row, .initials), expires: expires.day)
            item.thing = .stock(stock)
            if shelf.stocks.contains(where: { $0.looksLike(stock) }) {
                (item.canAdd, item.notices) = (false, [.saved])
            } else if kept.contains(where: { $0.looksLike(stock) }) {
                (item.canAdd, item.notices) = (false, [.repeated])
            } else if shelf.stocks.contains(where: { same($0.name, name) && $0.concentration == label }) {
                item.notices.insert(.similar, at: 0)
            }
            // A heading in the text is hardly a bottle, and is still there to be put back.
            item.isSkipped = isSkipped(sheet, row.id, usually: row.isHeading, canAdd: item.canAdd)
            if !item.isSkipped {
                kept.append(stock)
                if place.spot != nil { used.insert(place) }
            }
            return item
        }
    }

    /// Where a bottle or a kit goes. A spot counts only in a box that has it, and only while it is empty.
    /// Anything else stays in the words of the paste, for the note.
    static func place(_ sheet: PasteSheet, _ row: PastedTable.Row, _ shelf: PasteShelf, _ places: inout PastePlaces, used: Set<Place>)
        -> (Place, notes: [String], notices: [Notice])
    {
        var notes: [String] = []
        var notices: [Notice] = []
        var place = Place(shelf.box)
        var spot = sheet.line(row, .spot)
        if var text = sheet.line(row, .location) {
            // "3" under "Box" is box 3.
            if text.allSatisfy(\.isNumber) || text.count == 1, let title = sheet.column(.location)?.title,
                case .none = places.find(text), !["location", "storage", "place", "where"].contains(PasteTitle(title).words) {
                text = "\(title) \(text)"
            }
            if spot == nil, case .none = places.find(text), let both = places.spot(text) {
                place = Place(both.location)
                spot = both.spot?.name
            } else if let id = places.findOrMake(text) {
                place = Place(id)
            } else {
                place = Place()
                notes += [sheet.labeled(row, .location)].compactMap(\.self)
                notices.append(places.find(text) == .several ? .severalPlaces(text) : .noPlace(text))
            }
        }
        guard let spot else { return (place, notes, notices) }
        let words = sheet.labeled(row, .spot) ?? spot
        guard let well = PasteSheet.well(spot), places.list[place.location]?.grid?.contains(well) == true else {
            return (place, notes + [words], notices + [.noSuchSpot(spot)])
        }
        guard !used.contains(Place(place.location, well)) else { return (place, notes + [words], notices + [.spotTaken(well.name)]) }
        place.spot = well
        return (place, notes, notices)
    }
}
