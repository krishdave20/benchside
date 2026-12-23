import Foundation

/// One list that text can be pasted into: what is in it now, and how the new things are saved.
/// The paste screens work from this alone, so every list has the same ones.
struct PasteJob {
    let kind: PasteKind
    /// Read again on every change, so two bottles never get one spot.
    let shelf: @MainActor () -> PasteShelf
    /// Saves everything that is ready. Gives back the way to undo it, if there is one.
    let save: @MainActor (PastePlan) -> (@MainActor () -> Void)?
}

@MainActor extension PasteJob {
    /// `box` takes the bottles that say nothing about where they are.
    static func stocks(_ shelf: ItemKeeper<Stock>, book: LocationBook, box: UUID? = nil) -> PasteJob {
        PasteJob(kind: .stocks) {
            PasteShelf(stocks: shelf.items, places: book.list, box: box, filled: book.filledPlaces)
        } save: { plan in
            let undoPlaces = book.add(plan.newPlaces)
            let new = plan.ready.compactMap { if case .stock(let stock)? = $0.thing { stock } else { nil } }
            for stock in new { shelf.put(stock) }
            for place in Set(new.compactMap(\.location)) { book.use(place) }
            return {
                for stock in new { shelf.remove(stock.id) }
                undoPlaces()
            }
        }
    }

    static func kits(_ lab: LabThings, book: LocationBook) -> PasteJob {
        PasteJob(kind: .kits) {
            PasteShelf(kits: lab.kits.items, places: book.list, filled: book.filledPlaces, opened: Copy.text("kit.opened"))
        } save: { plan in
            let new = plan.ready.compactMap { if case .kit(let kit)? = $0.thing { kit } else { nil } }
            let undoPlaces = book.add(plan.newPlaces)
            for kit in new { lab.kits.put(kit) }
            for place in Set(new.compactMap(\.location)) { book.use(place) }
            return {
                for kit in new { lab.kits.remove(kit.id) }
                undoPlaces()
            }
        }
    }

    static func low(_ lab: LabThings) -> PasteJob {
        PasteJob(kind: .low) {
            PasteShelf(low: lab.low.items)
        } save: { plan in
            let new = plan.ready.compactMap { if case .low(let item)? = $0.thing { item } else { nil } }
            for item in new { lab.low.put(item) }
            return { for item in new { lab.low.remove(item.id) } }
        }
    }

    static func locations(_ book: LocationBook) -> PasteJob {
        PasteJob(kind: .locations) {
            PasteShelf(places: book.list)
        } save: { plan in
            book.add(plan.newPlaces + plan.ready.compactMap { if case .location(let place)? = $0.thing { place } else { nil } })
        }
    }

    /// For a list of only words. `add` gives back the way to undo one, if there is one.
    static func words(_ saved: @escaping @MainActor () -> [String], add: @escaping @MainActor ([String]) -> (@MainActor () -> Void)?) -> PasteJob {
        PasteJob(kind: .words) {
            PasteShelf(names: saved())
        } save: { plan in
            add(plan.ready.compactMap { if case .words(let words)? = $0.thing { words } else { nil } })
        }
    }

    /// For a recipe or a mix that is still being written. Each part has a name, a number and a unit.
    static func parts(_ kind: PasteKind, names: @escaping @MainActor () -> [String], add: @escaping @MainActor ([(name: String, number: Double, unit: String)]) -> (@MainActor () -> Void)?)
        -> PasteJob
    {
        PasteJob(kind: kind) {
            PasteShelf(names: names())
        } save: { plan in
            add(plan.ready.compactMap { if case .part(let name, let number, let unit)? = $0.thing { (name, number, unit) } else { nil } })
        }
    }

    static func samples(_ map: @escaping @MainActor () -> PlateMap, change: @escaping @MainActor (PlateMap) -> Void) -> PasteJob {
        PasteJob(kind: .samples) {
            let map = map()
            return PasteShelf(names: map.samples.map(\.name), grid: map.shape, taken: map.filled.union(map.painted.keys))
        } save: { plan in
            let before = map()
            var new = before
            for case .sample(let name, let wells)? in plan.ready.map(\.thing) {
                guard let id = new.addSample(name) else { continue }
                // The plan has checked that these are free.
                try? new.paint(wells, with: id)
            }
            change(new)
            return { change(before) }
        }
    }
}

extension LocationBook {
    /// Every spot with something in it.
    var filledPlaces: Set<Place> { Set(list.all.flatMap { box in filled(in: box.id).keys.map { Place(box.id, $0) } }) }

    /// Adds locations, outer ones first. The undo leaves any that something has been put in since.
    func add(_ places: [Location]) -> @MainActor () -> Void {
        for place in places { put(place) }
        return { [self] in
            // A location can stand before the one it is in, so this goes on until nothing more is empty.
            var left = Set(places.map(\.id))
            while let empty = left.first(where: { count(in: $0) == 0 && list.locations(in: $0).isEmpty }) {
                remove(empty)
                left.remove(empty)
            }
        }
    }
}

extension RecipeDraft.Part {
    /// Nil for a unit that recipes do not have.
    init?(pasted name: String, _ number: Double, _ symbol: String) {
        guard let unit = RecipeDraft.Unit.allCases.first(where: { $0.symbol == symbol }) else { return nil }
        self.init(name: name, number: NumberEntry.text(number), unit: unit)
    }
}

extension MixSheet.Reagent {
    /// A mix is written in µL, so mL are turned into them.
    init?(pasted name: String, _ number: Double, _ symbol: String) {
        guard let unit = Volume.Unit(rawValue: symbol) else { return nil }
        let volume = unit == .microliters ? number : Volume(number, unit).value(in: .microliters)
        self.init(name: name, volume: NumberEntry.text(Double(String(format: "%.12g", volume)) ?? volume))
    }
}
