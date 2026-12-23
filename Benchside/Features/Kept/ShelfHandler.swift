import Foundation
import Lexicon

/// Everything voice can do with bottles and locations. The same work as the screens, without them.
@MainActor final class ShelfHandler: ThingHandler {
    /// What a request comes down to: what to tell the person, and the work itself if it can go
    /// ahead. Both come from one place, so what is read back is what happens.
    struct Decision {
        let plan: ThingPlan
        var act: (@MainActor () throws -> ThingOutcome)?
    }

    /// Something changed between the read-back and the yes.
    struct Changed: LocalizedError {
        var errorDescription: String? { Copy.text("kept.changed") }
    }

    let kinds: Set<ThingRequest.Kind> = [.stock, .location]
    let shelf: ItemKeeper<Stock>
    let book: LocationBook
    let profile: ProfileKeeper
    let lexicon: LabLexicon
    /// Kits share the locations, so they are part of what is in one.
    let kits: ItemKeeper<ReagentKit>?
    let today: () -> CalendarDay
    /// Shows saved things on screen. Set by the app.
    var show: ([KeptThing]) -> Void = { _ in }
    private var planned: (request: ThingRequest, plan: ThingPlan)?

    init(
        shelf: ItemKeeper<Stock>, book: LocationBook, profile: ProfileKeeper, lexicon: LabLexicon,
        kits: ItemKeeper<ReagentKit>? = nil, today: @escaping () -> CalendarDay = { .today }
    ) {
        self.shelf = shelf
        self.book = book
        self.profile = profile
        self.lexicon = lexicon
        self.kits = kits
        self.today = today
    }

    var names: [String] { Set(shelf.items.map(\.name) + book.list.all.map(\.name)).sorted() }

    func plan(_ request: ThingRequest) -> ThingPlan? {
        let plan = decide(request)?.plan
        planned = plan.map { (request, $0) }
        return plan
    }

    func carryOut(_ request: ThingRequest) throws -> ThingOutcome {
        guard let decision = decide(request), let act = decision.act else { throw Changed() }
        // The yes was for the words that were read back. If they would be different now, it is void.
        if let planned, planned.request == request, planned.plan != decision.plan { throw Changed() }
        return try act()
    }

    private func decide(_ request: ThingRequest) -> Decision? {
        switch request.kind {
        case .stock: stock(request)
        case .location: location(request)
        case nil: unnamedKind(request)
        default: nil
        }
    }

    /// "Delete box A" does not say if that is a bottle or a location, so what is saved decides.
    private func unnamedKind(_ request: ThingRequest) -> Decision? {
        if request.action == .make { return request.details[.concentration] == nil ? nil : stock(request) }
        if request.action == .find { return find(request) }
        if let picked = request.picked[.name] { return shelf[picked] == nil ? location(request) : stock(request) }
        guard let name = request.name else { return nil }
        let bottles = finder.bottles(named: name)
        let places = book.list.matching(name)
        switch (bottles.isEmpty, places.isEmpty) {
        case (true, true): return nil
        case (false, true): return stock(request)
        case (true, false): return location(request)
        case (false, false): return Decision(plan: .which(.name, bottles.map(choice) + places.map(choice)))
        }
    }

    // MARK: Shared by bottles and locations

    var finder: KeptFinder { KeptFinder(stocks: shelf.items, places: book.list, lexicon: lexicon, kits: kits?.items ?? []) }
    var text: StockText { StockText(places: book.list) }

    func choice(_ stock: Stock) -> ThingRequest.Choice { .init(id: stock.id, label: text.label(stock), spoken: text.label(stock, spoken: true)) }
    func choice(_ place: Location) -> ThingRequest.Choice {
        .init(id: place.id, label: book.list.label(place.id) ?? place.name)
    }

    func refused(_ key: String, _ words: String...) -> Decision {
        Decision(plan: .refused(words.isEmpty ? Copy.text(key) : Copy.text(key, words[0])))
    }

    /// `words` is called twice: for the screen, "mg/mL", and for the voice, "milligrams per milliliter".
    func ready(
        _ words: (_ spoken: Bool) -> String, needsYes: Bool = true, act: @escaping @MainActor () throws -> ThingOutcome
    ) -> Decision {
        Decision(plan: .ready(readBack: words(false), spoken: words(true), needsYes: needsYes), act: act)
    }

    /// Says what was done. If it did not reach the file, it says that too, so "saved" is never
    /// heard for something that will be gone tomorrow.
    func outcome(
        _ words: (_ spoken: Bool) -> String, undo: (@MainActor () -> Void)? = nil, open: (@MainActor () -> Void)? = nil
    ) -> ThingOutcome {
        var warnings: [String] = []
        if shelf.notice == .notSaved { warnings.append(text.notice(.notSaved)) }
        if book.keeper.notice == .notSaved { warnings.append(LocationText().notice(.notSaved)) }
        func all(_ spoken: Bool) -> String { ([words(spoken)] + warnings).joined(separator: " ") }
        return ThingOutcome(message: all(false), spoken: all(true), undo: undo, open: open)
    }

    /// A location that was said with the request. It is optional, so nothing is asked unless the
    /// words do not fit exactly one.
    enum Where {
        case notSaid, nowhere
        case at(Location)
        case ask(ThingPlan)
    }

    func place(_ request: ThingRequest) -> Where {
        if let picked = book.list[request.picked[.location]] { return .at(picked) }
        guard case .words(let words)? = request.details[.location], let said = words.nilIfBlank else { return .notSaid }
        return named(said)
    }

    func named(_ said: String) -> Where {
        let matches = book.list.matching(said)
        if matches.count == 1 { return .at(matches[0]) }
        if matches.count > 1 { return .ask(.which(.location, matches.map(choice))) }
        if Self.nowhere.contains(said.lowercased()) { return .nowhere }
        // Asked again rather than refused, so the rest of what was said is not lost.
        return .ask(.missing(.location, question: close(said).map { Copy.text("kept.ask.close", said, $0) }
            ?? Copy.text("kept.ask.location", said)))
    }

    /// "Box A or Box B", if a saved name is close to what was heard. The person says which, and
    /// nothing is made or picked from it.
    func close(_ said: String) -> String? {
        let names = Set(book.list.close(to: said).map(\.name)).sorted()
        return names.isEmpty ? nil : names.formatted(.list(type: .or))
    }

    func noPlace(_ name: String) -> Decision {
        Decision(plan: .refused(close(name).map { Copy.text("kept.noPlace.close", name, $0) } ?? Copy.text("kept.noPlace", name)))
    }

    private static let nowhere: Set<String> = ["none", "nowhere", "no location", "skip", "skip it", "leave it out"]
}
