import Foundation

/// Spots in boxes, racks and plates: "put the kan in box A, C4", "what's in C4 of box A?" and
/// "next free spot in box A".
extension ShelfHandler {
    /// Where a bottle should go.
    enum Goal {
        case notSaid
        case to(Place)
        case ask(ThingPlan)
    }

    /// `now` is where the bottle is, so "move it to C5" stays in the same box. A spot that cannot
    /// be used is asked about again, so the rest of what was said is not lost.
    func goal(_ request: ThingRequest, for bottle: UUID? = nil, now: Place = Place()) -> Goal {
        var said: String?
        if case .words(let words)? = request.details[.location] { said = words.nilIfBlank }
        // A location can be called "Box C4", so all the words together are tried first.
        let whole = said.map(book.list.matching) ?? []
        let picked = book.list[request.picked[.location]]
        guard let said, let spot = SpotWords(said), whole.isEmpty else {
            return switch place(request) {
            case .notSaid: .notSaid
            case .nowhere: .to(Place())
            case .at(let place): .to(place.id == now.location ? now : Place(place.id))
            case .ask(let plan): .ask(plan)
            }
        }
        let box: Location
        if let known = picked ?? (spot.place == nil ? book.list[now.location] : nil) {
            box = known
        } else if let name = spot.place {
            switch named(name) {
            case .at(let place): box = place
            case .ask(let plan): return .ask(plan)
            case .nowhere, .notSaid: return .to(Place())
            }
        } else {
            return .ask(again("kept.ask.box"))
        }
        let label = book.list.label(box.id) ?? box.name
        guard let grid = box.grid else { return .ask(again("kept.noSpots", label)) }
        switch spot.spot {
        case .nextFree:
            // Already in a spot there, and nobody said which other one.
            guard let free = book.nextFree(in: box.id) else { return .ask(again("kept.full", label)) }
            return .to(Place(box.id, free))
        case .well(let well):
            guard grid.contains(well) else { return .ask(again("kept.noSuchSpot", label, last(in: grid).name)) }
            let place = Place(box.id, well)
            guard let other = book.occupant(of: place, besides: bottle) else { return .to(place) }
            let taken = Copy.text("kept.taken", well.name, label, name(of: other))
            let next = book.nextFree(in: box.id).map { Copy.text("kept.taken.next", $0.name) }
            return .ask(.missing(.location, question: [taken, next].compactMap(\.self).joined(separator: " ")))
        }
    }

    /// What is in one spot, or which spot is free. Nil if the request is about neither.
    func lookAtSpot(_ request: ThingRequest) -> Decision? {
        guard request.kind == nil || request.kind == .location, request.picked[.name] == nil,
            let name = request.name, let said = SpotWords(name), book.list.matching(name).isEmpty
        else { return nil }
        var words = said.place
        if case .words(let answer)? = request.details[.location] { words = SpotWords(answer)?.place ?? answer }
        // "Find C4" could be a bottle with that name.
        if request.kind == nil {
            guard words != nil || request.picked[.location] != nil, finder.bottles(named: name).isEmpty else { return nil }
        }
        let box: Location
        if let picked = book.list[request.picked[.location]] {
            box = picked
        } else if let words {
            switch named(words) {
            case .at(let place): box = place
            case .ask(let plan): return Decision(plan: plan)
            case .nowhere, .notSaid: return nil
            }
        } else {
            return Decision(plan: again("kept.ask.box"))
        }
        let label = book.list.label(box.id) ?? box.name
        guard let grid = box.grid else { return refused("kept.noSpots.look", label) }
        func answer(_ words: @escaping (Bool) -> String) -> Decision {
            ready(words, needsYes: false) { [self] in outcome(words, open: { [self] in show([.location(box)]) }) }
        }
        switch said.spot {
        case .nextFree:
            guard let free = book.nextFree(in: box.id) else { return answer { _ in Copy.text("kept.full.look", label) } }
            return answer { _ in Copy.text("kept.nextFree", free.name, label) }
        case .well(let well):
            guard grid.contains(well) else {
                return Decision(plan: .refused(Copy.text("kept.noSuchSpot.look", label, last(in: grid).name)))
            }
            guard let thing = book.occupant(of: Place(box.id, well), besides: nil) else {
                return answer { _ in Copy.text("kept.spotEmpty", well.name, label) }
            }
            let bottle = shelf[thing]
            return answer { [self] spoken in
                let what = bottle.map { [$0.name, text.strength($0, spoken: spoken)].compactMap(\.self).joined(separator: ", ") } ?? self.name(of: thing)
                return Copy.text("kept.inSpot", well.name, label, what)
            }
        }
    }

    private func name(of thing: UUID) -> String { shelf[thing]?.name ?? kits?[thing]?.name ?? Copy.text("kept.something") }

    private func last(in grid: GridShape) -> Well { Well(row: grid.rows - 1, column: grid.columns - 1) }

    private func again(_ key: String, _ words: String...) -> ThingPlan {
        let question = switch words.count {
        case 0: Copy.text(key)
        case 1: Copy.text(key, words[0])
        default: Copy.text(key, words[0], words[1])
        }
        return .missing(.location, question: question)
    }
}
