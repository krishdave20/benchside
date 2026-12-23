import Foundation

/// Spots in boxes, racks and plates. Every move goes through here, so two things never share one.
extension LocationBook {
    enum SpotProblem: Error, Hashable {
        /// Holds what is there now.
        case taken(UUID)
        case noSuchSpot
        /// The thing or the location has been deleted.
        case gone
    }

    struct Move {
        let thing: UUID
        let from: Place
        let to: Place
    }

    // MARK: Looking

    func place(of thing: UUID) -> Place? { holder(of: thing)?.place(of: thing) }

    /// What is in each spot. If a damaged file has two in one, the second is not here, and the box
    /// then lists it as having no spot.
    func filled(in location: UUID) -> [Well: UUID] {
        guard let grid = list[location]?.grid else { return [:] }
        var filled: [Well: UUID] = [:]
        for holder in holders {
            for thing in holder.things(in: location) {
                guard let spot = holder.place(of: thing)?.spot, grid.contains(spot), filled[spot] == nil else { continue }
                filled[spot] = thing
            }
        }
        return filled
    }

    /// What is in the location, but in no spot of it.
    func loose(in location: UUID) -> [UUID] {
        let placed = Set(filled(in: location).values)
        return holders.flatMap { $0.things(in: location) }.filter { !placed.contains($0) }
    }

    /// The first empty one, along each row. Nil if it is full or has no spots.
    func nextFree(in location: UUID) -> Well? {
        let filled = filled(in: location)
        return list[location]?.grid?.wells(.acrossRows).first { filled[$0] == nil }
    }

    /// What has the spot, unless that is the thing itself.
    func occupant(of place: Place, besides thing: UUID?) -> UUID? {
        guard let location = place.location, let spot = place.spot else { return nil }
        let there = filled(in: location)[spot]
        return there == thing ? nil : there
    }

    /// True if the thing has a spot that its location really has.
    func hasSpot(_ thing: UUID) -> Bool { place(of: thing).map { list.spot(of: $0) != nil } ?? false }

    // MARK: Moving

    /// Moves one thing, and gives back the way to undo it. Never pushes anything out.
    @discardableResult
    func move(_ thing: UUID, to place: Place) throws -> @MainActor () -> Void {
        guard let old = self.place(of: thing) else { throw SpotProblem.gone }
        try check(place)
        if let other = occupant(of: place, besides: thing) { throw SpotProblem.taken(other) }
        holder(of: thing)?.put(thing, at: place)
        use(place.location)
        return { [self] in restore([Move(thing: thing, from: old, to: place)]) }
    }

    /// Moves a thing to a spot that is in use, after the person said so. Two that both had a spot
    /// swap. Otherwise the one that was there stays in the box without a spot.
    @discardableResult
    func trade(_ thing: UUID, to place: Place) throws -> @MainActor () -> Void {
        guard let old = self.place(of: thing) else { throw SpotProblem.gone }
        try check(place)
        guard let other = occupant(of: place, besides: thing) else { return try move(thing, to: place) }
        // Out of the way first, so that at no moment two are in one spot.
        holder(of: thing)?.put(thing, at: Place(old.location))
        let new = makeRoom(at: place, for: thing, from: old)
        holder(of: thing)?.put(thing, at: place)
        use(place.location)
        return { [self] in
            restore([Move(thing: thing, from: old, to: place), Move(thing: other, from: place, to: new ?? Place(place.location))])
        }
    }

    /// Clears a spot for a thing that is about to be saved there. Says where the other one went.
    @discardableResult
    func makeRoom(at place: Place, for thing: UUID, from old: Place?) -> Place? {
        guard let other = occupant(of: place, besides: thing) else { return nil }
        let swaps = old.map { list.spot(of: $0) != nil && occupant(of: $0, besides: thing) == nil } ?? false
        let new = swaps ? old ?? Place(place.location) : Place(place.location)
        holder(of: other)?.put(other, at: new)
        return new
    }

    /// Puts things back where they were. Anything moved again since stays, and nothing takes a
    /// spot that has been filled in the meantime.
    func restore(_ moves: [Move]) {
        let still = moves.filter { place(of: $0.thing) == $0.to }
        for move in still { holder(of: move.thing)?.put(move.thing, at: Place(move.to.location)) }
        for move in still {
            let isThere = move.from.location == nil || list[move.from.location] != nil
            let isFree = occupant(of: move.from, besides: move.thing) == nil
            let back = !isThere ? Place() : isFree ? move.from : Place(move.from.location)
            holder(of: move.thing)?.put(move.thing, at: back)
        }
    }

    private func check(_ place: Place) throws {
        guard let id = place.location else { return }
        guard let location = list[id] else { throw SpotProblem.gone }
        if let spot = place.spot, location.grid?.contains(spot) != true { throw SpotProblem.noSuchSpot }
    }

    private func holder(of thing: UUID) -> (any LocationHolder)? { holders.first { $0.place(of: thing) != nil } }
}
