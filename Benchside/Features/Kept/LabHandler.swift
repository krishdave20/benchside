import Foundation
import Lexicon

/// Voice for the smaller things beside the bottles. It works like `ShelfHandler`: what is read back
/// and what is done come from one decision.
@MainActor final class LabHandler: ThingHandler {
    typealias Decision = ShelfHandler.Decision

    let kinds: Set<ThingRequest.Kind> = [.kit, .lowItem, .recipe]
    let lab: LabThings
    let shelf: ItemKeeper<Stock>
    let lexicon: LabLexicon
    /// To say where a kit is, and to put it back there. Nil where nothing has a location.
    let book: LocationBook?
    let today: () -> CalendarDay
    private var planned: (request: ThingRequest, plan: ThingPlan)?

    init(
        lab: LabThings, shelf: ItemKeeper<Stock>, lexicon: LabLexicon, book: LocationBook? = nil,
        today: @escaping () -> CalendarDay = { .today }
    ) {
        self.lab = lab
        self.shelf = shelf
        self.lexicon = lexicon
        self.book = book
        self.today = today
    }

    var names: [String] { Set(lab.kits.items.map(\.name) + lab.recipes.items.map(\.name)).sorted() }

    func plan(_ request: ThingRequest) -> ThingPlan? {
        let plan = decide(request)?.plan
        planned = plan.map { (request, $0) }
        return plan
    }

    func carryOut(_ request: ThingRequest) throws -> ThingOutcome {
        guard let decision = decide(request), let act = decision.act else { throw ShelfHandler.Changed() }
        if let planned, planned.request == request, planned.plan != decision.plan { throw ShelfHandler.Changed() }
        return try act()
    }

    private func decide(_ request: ThingRequest) -> Decision? {
        switch request.kind {
        case .kit: kit(request)
        case .lowItem: lowItem(request)
        case .recipe: recipe(request)
        default: nil
        }
    }

    // MARK: Shared

    func ready(
        _ words: (_ spoken: Bool) -> String, needsYes: Bool = true, act: @escaping @MainActor () throws -> ThingOutcome
    ) -> Decision {
        Decision(plan: .ready(readBack: words(false), spoken: words(true), needsYes: needsYes), act: act)
    }

    func refused(_ words: String) -> Decision { Decision(plan: .refused(words)) }

    /// An answer. It changes nothing, so it needs no yes.
    func answer(_ words: (_ spoken: Bool) -> String) -> Decision {
        let (shown, spoken) = (words(false), words(true))
        return ready({ $0 ? spoken : shown }, needsYes: false) { ThingOutcome(message: shown, spoken: spoken) }
    }

    /// Says so when a change did not reach the file.
    func done(_ words: String, spoken: String? = nil, isSaved: Bool, undo: @escaping @MainActor () -> Void) -> ThingOutcome {
        let warning = isSaved ? "" : " " + Copy.text("pipette.notice.notSaved")
        return ThingOutcome(message: words + warning, spoken: (spoken ?? words) + warning, undo: undo)
    }
}
