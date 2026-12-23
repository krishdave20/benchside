import Foundation

/// Words for a protocol's materials and the bottles that go with them.
@MainActor struct MaterialText {
    let materials: MaterialDesk
    private var stocks: StockText { StockText(places: materials.book.list) }

    /// "50 mg/mL, C4, Box A, Freezer 2. Running low." The strength is there whenever the label has
    /// one, because a list that says only "PBS" fits a bottle of 10X too.
    func line(_ stock: Stock, spoken: Bool = false, inside root: Location? = nil) -> String {
        let text = stocks
        let first = [text.strength(stock, spoken: spoken), place(stock, inside: root)].compactMap(\.self).joined(separator: ", ")
        return ([first.nilIfBlank ?? Copy.text("getout.saved")] + warnings(stock, spoken: spoken)).joined(separator: ". ")
    }

    /// "C4, Box A". Under a heading that says "Freezer 2", that part is left out.
    func place(_ stock: Stock, inside root: Location? = nil) -> String? {
        guard let label = materials.book.list.label(stock.place) else { return nil }
        guard let root else { return label }
        if label == root.name { return nil }
        return label.hasSuffix(", \(root.name)") ? String(label.dropLast(root.name.count + 2)) : label
    }

    /// Only what matters now: an expiry date that has passed or is near, and the running low list.
    func warnings(_ stock: Stock, spoken: Bool = false) -> [String] {
        [
            stocks.nearExpiry(stock.expires, today: materials.today, spoken: spoken),
            materials.isLow(stock.name) ? Copy.text("getout.low") : nil,
        ].compactMap(\.self)
    }

    func count(_ count: Int) -> String { Copy.text("getout.several", String(count)) }

    func title(_ kind: GetOutList.Group.Kind, hasBottles: Bool = true) -> String {
        switch kind {
        case .choose: Copy.text("getout.group.choose")
        case .place(let place): place.name
        case .noPlace: Copy.text("getout.group.noPlace")
        // Somebody who saves no bottles just has a list.
        case .notSaved: Copy.text(hasBottles ? "getout.group.notSaved" : "protocol.materials")
        }
    }
}

/// Words for a bottle in the record of a run. They come from the record alone.
struct UsedBottleText {
    private let stocks = StockText()

    /// "Kanamycin: kan, 50 mg/mL, made Dec 1, 2026, expiry date Jan 9, 2027, lot 14". The name comes
    /// once if the protocol and the label say the same.
    func line(_ used: UsedBottle, spoken: Bool = false) -> String {
        if used.name.localizedCaseInsensitiveCompare(used.materialName) == .orderedSame { return label(used, spoken: spoken) }
        return Copy.text("getout.used", used.materialName, label(used, spoken: spoken))
    }

    func label(_ used: UsedBottle, spoken: Bool = false) -> String {
        [
            used.name, used.concentration.map { stocks.concentration($0, spoken: spoken) },
            used.made.map { Copy.text("stock.made.on", stocks.day($0, spoken: spoken)) }, expiry(used, spoken: spoken), used.note,
        ].compactMap(\.self).joined(separator: ", ")
    }

    /// Says so if the date had passed on the day the bottle was used.
    private func expiry(_ used: UsedBottle, spoken: Bool) -> String? {
        used.expires.map { day in
            day < CalendarDay(used.at) ? Copy.text("getout.used.expired", stocks.day(day, spoken: spoken)) : stocks.expiry(day, spoken: spoken)
        }
    }
}
