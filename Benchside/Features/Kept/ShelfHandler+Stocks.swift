import Foundation

extension ShelfHandler {
    func stock(_ request: ThingRequest) -> Decision? {
        switch request.action {
        case .make: make(request)
        case .find: find(request)
        case .change: one(request) { change($0, request) }
        case .remove: one(request) { remove($0) }
        case .open: one(request) { open($0) }
        case .start, .end: nil
        }
    }

    /// Runs `then` if the request means exactly one bottle. It never picks between two.
    private func one(_ request: ThingRequest, _ then: (Stock) -> Decision) -> Decision {
        if let picked = request.picked[.name] { return shelf[picked].map(then) ?? refused("kept.gone") }
        guard let name = request.name?.nilIfBlank else {
            return Decision(plan: .missing(.name, question: Copy.text("kept.ask.bottle")))
        }
        let bottles = finder.bottles(named: name)
        switch bottles.count {
        case 0: return refused("kept.noBottle", name)
        case 1: return then(bottles[0])
        default: return Decision(plan: .which(.name, bottles.map(choice)))
        }
    }

    // MARK: Add

    private func make(_ request: ThingRequest) -> Decision {
        guard let name = request.name?.nilIfBlank else {
            return Decision(plan: .missing(.name, question: Copy.text("stock.problem.noName")))
        }
        // A label can go without one, but only if the person says so. A forgotten one is asked about.
        let concentration: LabelConcentration?
        switch request.details[.concentration] {
        case .concentration(let said)?: concentration = said
        case .noConcentration?: concentration = nil
        default: return Decision(plan: .missing(.concentration, question: Copy.text("kept.ask.concentration")))
        }
        // The same starting values as the form: today, and the person's own initials.
        var stock = Stock(name: name, concentration: concentration, made: today(), initials: profile.profile.initials)
        if let ask = fill(&stock, from: request) { return Decision(plan: ask) }
        guard !shelf.items.contains(where: { $0.looksLike(stock) }) else { return refused("stock.problem.twin") }
        let made = stock
        return ready({ Copy.text("kept.add", text.label(made, spoken: $0)) }) { [self] in
            var bottle = made
            bottle.place = Place()
            shelf.put(bottle)
            do {
                if made.location != nil { try book.move(made.id, to: made.place) }
            } catch {
                shelf.remove(made.id)
                throw Changed()
            }
            return done("kept.added", made) { [self] in shelf.remove(made.id) }
        }
    }

    /// Puts in the optional details that were said. Gives back a question if one does not fit.
    private func fill(_ stock: inout Stock, from request: ThingRequest) -> ThingPlan? {
        switch goal(request, for: stock.id, now: stock.place) {
        case .notSaid: break
        case .to(let place): stock.place = place
        case .ask(let plan): return plan
        }
        // "Last week" is good enough to search by, but a label has one day.
        if case .days? = request.details[.madeOn] { return .missing(.madeOn, question: Copy.text("kept.ask.day")) }
        if case .day(let day)? = request.details[.madeOn] {
            guard day <= today() else {
                return .missing(.madeOn, question: Copy.text("kept.ask.futureDay"))
            }
            stock.made = day
        }
        if case .words(let words)? = request.details[.initials], let said = words.nilIfBlank {
            stock.initials = Self.initials(said)
        }
        if case .words(let words)? = request.details[.text], let note = words.nilIfBlank { stock.note = note }
        return nil
    }

    /// "a t", "AT" and "Ada Test" all give "AT". The read-back shows it, so it can be corrected.
    static func initials(_ said: String) -> String {
        let parts = said.split { $0.isWhitespace || $0 == "." }
        if parts.allSatisfy({ $0.count == 1 }) { return parts.joined().uppercased() }
        if parts.count == 1, said.count <= 4 { return said.uppercased() }
        return Profile.initials(of: said) ?? said
    }

    // MARK: Change, delete, open

    private func change(_ old: Stock, _ request: ThingRequest) -> Decision {
        // "Change the kan" with nothing else said opens the label, to finish by hand.
        guard !request.details.isEmpty || request.picked[.location] != nil else { return open(old) }
        if request.details[.thaws] != nil { return thaw(old, request) }
        var new = old
        if case .words(let words)? = request.details[.newName], let name = words.nilIfBlank { new.name = name }
        if case .concentration(let concentration)? = request.details[.concentration] { new.concentration = concentration }
        if let ask = fill(&new, from: request) { return Decision(plan: ask) }
        guard new != old else { return refused("kept.same") }
        let changed = new
        guard !shelf.items.contains(where: { $0.id != changed.id && $0.looksLike(changed) }) else {
            return refused("stock.problem.twin")
        }
        return ready({ Copy.text("kept.change", text.label(old, spoken: $0), text.label(changed, spoken: $0)) }) { [self] in
            // The move first, because it is the part that can fail.
            let back = changed.place == old.place ? nil : try book.move(old.id, to: changed.place)
            if shelf[old.id] != changed { shelf.put(changed) }
            return done("kept.changedTo", changed) { [self] in
                guard let now = shelf[old.id] else { return }
                var words = old
                words.place = now.place
                if words != now { shelf.put(words) }
                back?()
            }
        }
    }

    /// One more thaw. It says the person's own limit if they set one, and nothing about the reagent.
    private func thaw(_ old: Stock, _ request: ThingRequest) -> Decision {
        if case .days? = request.details[.madeOn] { return Decision(plan: .missing(.madeOn, question: Copy.text("kit.ask.day"))) }
        var day = today()
        if case .day(let said)? = request.details[.madeOn] { day = said }
        guard day <= today() else { return Decision(plan: .missing(.madeOn, question: Copy.text("kit.ask.day"))) }
        return ready({ Copy.text("thaw.confirm", text.label(old, spoken: $0), text.day(day, spoken: $0)) }) { [self] in
            guard let now = shelf[old.id] else { throw Changed() }
            let thawed = now.thawed(on: day)
            shelf.put(thawed)
            return outcome({
                [thawed.name, ThawText().line(thawed, spoken: $0)].compactMap(\.self).joined(separator: ": ")
                    + "." + (ThawText().limit(thawed).map { " " + $0 } ?? "")
            }, undo: { [self] in
                if let stock = shelf[old.id] { shelf.put(stock.withoutThaw(on: day)) }
            }, open: { [self] in show([.stock(thawed)]) })
        }
    }

    private func remove(_ stock: Stock) -> Decision {
        ready({ Copy.text("kept.delete", text.label(stock, spoken: $0)) }) { [self] in
            let offer = shelf.delete(stock, book: book)
            return outcome({ _ in offer.words }, undo: offer.undo)
        }
    }

    private func open(_ stock: Stock) -> Decision {
        ready({ text.label(stock, spoken: $0) }, needsYes: false) { [self] in
            outcome({ text.label(stock, spoken: $0) }, open: { [self] in show([.stock(stock)]) })
        }
    }

    private func done(_ key: String, _ stock: Stock, undo: @escaping @MainActor () -> Void) -> ThingOutcome {
        outcome(
            { Copy.text(key, text.label(stock, spoken: $0)) }, undo: undo, open: { [self] in show([.stock(stock)]) })
    }
}
