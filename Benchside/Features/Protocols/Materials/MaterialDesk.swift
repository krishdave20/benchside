import Foundation
import Lexicon
import Observation

/// Joins what a protocol lists to the person's own bottles, their locations and the running low
/// list. The screens and the voice both ask here. It never counts anything down.
@MainActor @Observable final class MaterialDesk {
    /// What the list is for. Before a run, ticks and picks wait for the next one to start.
    enum Source: Hashable { case saved(SavedProtocol.ID), run(ProtocolRun.ID) }

    let desk: ProtocolDesk
    let library: ItemKeeper<SavedProtocol>
    let shelf: ItemKeeper<Stock>
    let book: LocationBook
    let lab: LabThings
    private let lexicon: LabLexicon
    private let now: () -> Date
    /// Taking every name apart is only needed again once the bottles change.
    @ObservationIgnored private var matcher: MaterialMatcher?

    init(
        desk: ProtocolDesk, library: ItemKeeper<SavedProtocol>, shelf: ItemKeeper<Stock>, book: LocationBook, lab: LabThings,
        lexicon: LabLexicon, now: @escaping () -> Date = { .now }
    ) {
        self.desk = desk
        self.library = library
        self.shelf = shelf
        self.book = book
        self.lab = lab
        self.lexicon = lexicon
        self.now = now
    }

    var today: CalendarDay { CalendarDay(now()) }

    // MARK: Looking

    func bottles(for material: Material) -> [Stock] {
        let stocks = shelf.items
        if let matcher, matcher.stocks == stocks { return matcher.bottles(for: material) }
        let new = MaterialMatcher(stocks: stocks, lexicon: lexicon)
        matcher = new
        return new.bottles(for: material)
    }

    /// The run, if the protocol has one under way.
    func current(_ source: Source) -> Source {
        guard case .saved(let id) = source, let open = desk.underWay(of: id) else { return source }
        return .run(open.id)
    }

    func materials(_ source: Source) -> [Material] {
        switch current(source) {
        case .saved(let id): library[id]?.content.materials ?? []
        case .run(let id): desk[id]?.run.original.materials ?? []
        }
    }

    func used(_ source: Source) -> [UsedBottle] {
        switch current(source) {
        case .saved(let id): desk.prepared[id]?.bottles ?? []
        case .run(let id): desk[id]?.bottles ?? []
        }
    }

    func list(_ source: Source) -> GetOutList {
        GetOutList(
            materials: materials(source), picks: Dictionary(used(source).map { ($0.material, $0.bottle) }) { $1 }, shelf: shelf.items,
            places: book.list, fits: bottles)
    }

    func isTicked(_ material: Material, _ source: Source) -> Bool {
        let id = material.id.uuidString
        return switch current(source) {
        case .saved(let item): desk.prepared[item]?.gotReady.contains(id) ?? false
        case .run(let run): desk[run]?.isReady(id) ?? false
        }
    }

    func isLow(_ name: String) -> Bool { lab.lowList.item(name) != nil }

    // MARK: Doing

    /// Ticking a bottle off says that it is the one in use. A single match is only a guess until then.
    func toggle(_ row: GetOutList.Row, _ source: Source) {
        let isTicked = !isTicked(row.material, source)
        tick(row.material, isTicked, source)
        // A pick among several was a choice of its own, and stays.
        if isTicked { use(row.bottle, for: row.material, source) } else if row.fits.count < 2 { use(nil, for: row.material, source) }
    }

    /// Picks one of several. Nil if it is none of them.
    func pick(_ bottle: Stock?, for material: Material, _ source: Source) { use(bottle, for: material, source) }

    private func tick(_ material: Material, _ isTicked: Bool, _ source: Source) {
        let id = material.id.uuidString
        switch current(source) {
        case .run(let run): desk.gotReady(run, id, isTicked)
        case .saved(let item):
            var prepared = desk.prepared[item] ?? Prepared()
            if isTicked { prepared.gotReady.insert(id) } else { prepared.gotReady.remove(id) }
            desk.prepared[item] = prepared
        }
    }

    private func use(_ bottle: Stock?, for material: Material, _ source: Source) {
        let used = bottle.map { UsedBottle($0, for: material, at: now()) }
        switch current(source) {
        case .run(let run): desk.use(used, for: material.id, in: run)
        case .saved(let item): desk.prepared[item, default: Prepared()].bottles.set(used, for: material.id)
        }
    }
}
