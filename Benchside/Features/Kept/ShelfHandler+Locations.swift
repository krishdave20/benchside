import Foundation

extension ShelfHandler {
    func location(_ request: ThingRequest) -> Decision? {
        switch request.action {
        case .make: make(request)
        case .find: find(request)
        case .change: one(request) { change($0, request) }
        case .remove: one(request) { remove($0, request) }
        case .open: one(request) { open($0) }
        case .start, .end: nil
        }
    }

    private func one(_ request: ThingRequest, _ then: (Location) -> Decision) -> Decision {
        if let picked = request.picked[.name] { return book.list[picked].map(then) ?? refused("kept.gone") }
        guard let name = request.name?.nilIfBlank else {
            return Decision(plan: .missing(.name, question: Copy.text("kept.ask.place")))
        }
        let places = book.list.matching(name)
        switch places.count {
        case 0: return refused("kept.noPlace", name)
        case 1: return then(places[0])
        default: return Decision(plan: .which(.name, places.map(choice)))
        }
    }

    /// "Box A, Freezer 2", for a location that may not be saved yet.
    private func label(_ place: Location) -> String {
        [place.name, book.list.label(place.inside)].compactMap(\.self).joined(separator: ", ")
    }

    /// The form's own rules: a name, no twin in the same place, and nothing inside itself.
    private func checked(_ draft: LocationDraft, _ then: (Location) -> Decision) -> Decision {
        do {
            return then(try draft.location(in: book.list))
        } catch {
            let problem = error as? LocationDraft.Problem ?? .noName
            return Decision(plan: .refused(LocationText().problem(problem)))
        }
    }

    private func make(_ request: ThingRequest) -> Decision {
        guard let name = request.name?.nilIfBlank else {
            return Decision(plan: .missing(.name, question: Copy.text("place.problem.noName")))
        }
        var draft = LocationDraft(name: name)
        switch place(request) {
        case .notSaid, .nowhere: break
        case .at(let outer): draft.inside = outer.id
        case .ask(let plan): return Decision(plan: plan)
        }
        return checked(draft) { made in
            ready(Copy.text("kept.addPlace", label(made))) { [self] in
                // Made anew each time it is asked about, so undo needs the one that was saved.
                book.put(made)
                return done("kept.added", made) { [self] in _ = book.remove(made.id) }
            }
        }
    }

    private func change(_ old: Location, _ request: ThingRequest) -> Decision {
        guard !request.details.isEmpty || request.picked[.location] != nil else { return open(old) }
        var draft = LocationDraft(old)
        if case .words(let words)? = request.details[.newName], let name = words.nilIfBlank { draft.name = name }
        switch place(request) {
        case .notSaid: break
        case .nowhere: draft.inside = nil
        case .at(let outer): draft.inside = outer.id
        case .ask(let plan): return Decision(plan: plan)
        }
        return checked(draft) { new in
            guard new != old else { return refused("kept.same") }
            return ready(Copy.text("kept.change", label(old), label(new))) { [self] in
                book.put(new)
                return done("kept.changedTo", new) { [self] in book.put(old) }
            }
        }
    }

    private func remove(_ place: Location, _ request: ThingRequest) -> Decision {
        let things = book.count(in: place.id)
        let inner = book.list.locations(in: place.id).count
        var target: Location?
        switch self.place(request) {
        case .notSaid, .nowhere: break
        case .at(let other):
            guard other.id != place.id else { return refused("kept.moveIntoSelf") }
            target = other
        case .ask(let plan): return Decision(plan: plan)
        }
        let kept = LocationText().deleteMessage(things: things, inner: inner)
        let move = things > 0 ? target.map { Copy.text("kept.moveThings", label($0)) } : nil
        let words = [Copy.text("kept.delete", label(place)), kept.nilIfBlank, move].compactMap(\.self)
        return ready(words.joined(separator: " ")) { [self] in
            let undo = book.remove(place.id, movingThingsTo: target?.id)
            return ThingOutcome(message: Copy.text("place.deleted", place.name), undo: undo)
        }
    }

    private func open(_ place: Location) -> Decision {
        ready(label(place), needsYes: false) { [self] in
            ThingOutcome(message: label(place), open: { [self] in show([.location(place)]) })
        }
    }

    private func done(_ key: String, _ place: Location, undo: @escaping @MainActor () -> Void) -> ThingOutcome {
        ThingOutcome(message: Copy.text(key, label(place)), undo: undo, open: { [self] in show([.location(place)]) })
    }
}
