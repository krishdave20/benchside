import Foundation

/// Words for the check screen of a pasted list.
struct PasteText {
    let kind: PasteKind
    /// The saved locations and the ones about to be made.
    var places = LocationList()
    private let quantities = QuantityText()

    init(kind: PasteKind, places: LocationList = LocationList()) {
        self.kind = kind
        self.places = places
    }

    func field(_ field: PasteField) -> String {
        Copy.text(field == .amount && kind == .stocks ? "paste.field.concentration" : "paste.field.\(field.rawValue)")
    }

    /// Everything that will be saved with the name.
    func detail(_ thing: PastedThing, spoken: Bool = false) -> String? {
        let words: String =
            switch thing {
            case .stock(let stock): StockText(places: places).detail(stock, spoken: spoken)
            case .kit(let kit): KitText(places: places).details(kit, spoken: spoken).joined(separator: "; ")
            case .low(let item): item.note ?? ""
            case .location(let place): location(place, spoken: spoken)
            case .part(_, let number, let unit): amount(number, unit, spoken: spoken)
            case .sample(_, let wells): WellRanges.text(wells)
            case .words: ""
            }
        return words.nilIfBlank
    }

    private func location(_ place: Location, spoken: Bool) -> String {
        let text = LocationText()
        return [
            places.label(place.inside).map { Copy.text("paste.inside", $0) }, place.kind.map { Copy.text("place.kind.\($0.rawValue)") },
            place.grid.map { spoken ? text.spokenSize($0) : text.size($0) },
        ].compactMap(\.self).joined(separator: ", ")
    }

    func amount(_ number: Double, _ unit: String, spoken: Bool = false) -> String {
        quantities.with(unit: unit, quantities.number(number, 15), spoken: spoken)
    }

    func number(_ number: Double) -> String { quantities.number(number, 15) }

    func need(_ need: PastePlan.Need) -> String {
        switch need {
        case .name: Copy.text("paste.need.name")
        case .amount: Copy.text("paste.need.amount")
        case .unit(let number): Copy.text("paste.need.unit", self.number(number))
        case .percent(let number): Copy.text("paste.percent.ask", "\(self.number(number))%")
        case .unclear(let text): Copy.text("paste.need.unclear", text)
        case .notPositive: Copy.text("paste.need.notPositive")
        case .overOneHundredPercent: Copy.text("stock.problem.overOneHundredPercent")
        }
    }

    func notice(_ notice: PastePlan.Notice) -> String {
        switch notice {
        case .saved: Copy.text("paste.notice.saved")
        case .repeated: Copy.text("paste.notice.repeated")
        case .similar: Copy.text(kind == .stocks ? "paste.notice.similar" : "paste.notice.sameName")
        case .noStrength: Copy.text("paste.notice.noStrength")
        case .ticked: Copy.text("paste.notice.ticked")
        case .dayOpen(let text): Copy.text("paste.notice.dayOpen", text)
        case .notADay(let text): Copy.text("paste.notice.notADay", text)
        case .notYet(let text): Copy.text("paste.notice.notYet", text)
        case .spotTaken(let text): Copy.text("paste.notice.spotTaken", text)
        case .noSuchSpot(let text): Copy.text("paste.notice.noSuchSpot", text)
        case .severalPlaces(let text): Copy.text("paste.notice.severalPlaces", text)
        case .noPlace(let text): Copy.text("paste.notice.noPlace", text)
        case .size(let text): Copy.text("paste.notice.size", text)
        case .kind(let text): Copy.text("paste.notice.kind", text)
        }
    }

    func cut(_ cut: PastedTable.Cut) -> String {
        switch cut {
        case .rows(let count): Copy.text("paste.cut.rows", String(count))
        case .characters: Copy.text("paste.cut.characters", number(Double(PastedTable.mostCharacters)))
        }
    }

    /// How many rows are ready, waiting and skipped.
    func summary(_ plan: PastePlan) -> String {
        let skipped = plan.items.count(where: \.isSkipped)
        return [
            Copy.text("paste.count.ready", String(plan.ready.count)),
            plan.waiting.isEmpty ? nil : Copy.text("paste.count.waiting", String(plan.waiting.count)),
            skipped == 0 ? nil : Copy.text("paste.count.skipped", String(skipped)),
        ].compactMap(\.self).joined(separator: ", ")
    }
}
