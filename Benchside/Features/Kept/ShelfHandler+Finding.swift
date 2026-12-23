import Foundation

extension ShelfHandler {
    /// How many are named before the rest are only counted. Longer lists are for the screen.
    private static let most = 5

    /// "Where's my kan?", "what's in box A?" and "what did I make on Monday?". Only looks.
    func find(_ request: ThingRequest) -> Decision? {
        if let answer = lookAtSpot(request) { return answer }
        // "What's in box A?" can name the location as the thing or as a detail. Both mean the same.
        if request.kind != .stock, request.details[.location] == nil, request.picked[.location] == nil {
            let bottles = request.kind == nil ? request.name.map { finder.bottles(named: $0) } ?? [] : []
            if bottles.isEmpty, let answer = lookIn(request) { return answer }
        }
        var query = KeptQuery(kinds: request.kind == .location ? [.location] : [.stock], name: request.name)
        switch request.details[.madeOn] {
        case .day(let day)?: query.made = day...day
        case .days(let days)?: query.made = days
        default: break
        }
        switch place(request) {
        case .notSaid, .nowhere: return answer(finder.things(query, in: nil), to: request)
        case .at(let place):
            if request.name == nil, request.kind != .location { query.kinds = [.stock, .location] }
            return answer(finder.things(query, in: place.id), to: request)
        case .ask(let plan): return Decision(plan: plan)
        }
    }

    /// Where a location is, and what is in it. Nil if the name is not a location and could still
    /// be something else.
    private func lookIn(_ request: ThingRequest) -> Decision? {
        let places = request.picked[.name].map { id in book.list[id].map { [$0] } ?? [] }
            ?? request.name.map(book.list.matching) ?? []
        guard let place = places.first else {
            guard request.kind == .location, let name = request.name else { return nil }
            return refused("kept.noPlace", name)
        }
        guard places.count == 1 else { return Decision(plan: .which(.name, places.map(choice))) }
        let things = finder.things(KeptQuery(), in: place.id)
        let label = book.list.label(place.id) ?? place.name
        func words(_ spoken: Bool) -> String {
            things.isEmpty ? Copy.text("kept.emptyPlace", label) : Copy.text("kept.inPlace", label, list(things, spoken))
        }
        return ready(words, needsYes: false) { [self] in
            outcome(words, open: { [self] in show([.location(place)]) })
        }
    }

    private func answer(_ things: [KeptThing], to request: ThingRequest) -> Decision? {
        guard !things.isEmpty else {
            // Without a kind, a name that is not here may belong to another feature.
            guard request.kind != nil || request.name == nil else { return nil }
            return request.name.map { refused("kept.noBottle", $0) } ?? refused("kept.nothing")
        }
        func words(_ spoken: Bool) -> String {
            let found = Copy.text("kept.found", list(things, spoken))
            guard things.count == 1, case .stock(let stock) = things[0], book.list[stock.location] == nil else { return found }
            return found + " " + Copy.text("kept.noLocation")
        }
        return ready(words, needsYes: false) { [self] in
            outcome(words, open: { [self] in show(things) })
        }
    }

    private func list(_ things: [KeptThing], _ spoken: Bool) -> String {
        let named = things.prefix(Self.most).map { thing in
            switch thing {
            case .stock(let stock): text.label(stock, spoken: spoken)
            case .location(let place): place.name
            // The searches here only ask for bottles and locations.
            case .topic, .session, .note: thing.name
            }
        }
        let rest = things.count - named.count
        return (named + (rest > 0 ? [Copy.text("kept.more", String(rest))] : [])).joined(separator: "; ")
    }
}
