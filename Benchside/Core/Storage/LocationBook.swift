import Foundation
import Observation

/// A saved list of things that can be kept somewhere.
@MainActor protocol LocationHolder: AnyObject {
    func things(in location: UUID) -> [UUID]
    func move(_ things: [UUID], to location: UUID?)
    /// Nil if it is not one of this list's.
    func place(of thing: UUID) -> Place?
    func put(_ thing: UUID, at place: Place)
}

extension ItemKeeper: LocationHolder where Item: Stored {
    func things(in location: UUID) -> [UUID] { items.filter { $0.location == location }.map(\.id) }

    func move(_ things: [UUID], to location: UUID?) {
        for id in things {
            guard var item = self[id] else { continue }
            item.location = location
            put(item)
        }
    }

    func place(of thing: UUID) -> Place? { self[thing]?.place }

    func put(_ thing: UUID, at place: Place) {
        guard var item = self[thing] else { return }
        item.place = place
        put(item)
    }
}

/// The locations, together with every list that points at them. Deleting a location has to reach
/// all of those lists, and must never delete what is in them.
@MainActor @Observable final class LocationBook {
    let keeper: ItemKeeper<Location>
    @ObservationIgnored let holders: [any LocationHolder]

    var list: LocationList { LocationList(keeper.items) }

    init(keeper: ItemKeeper<Location>, holders: [any LocationHolder]) {
        self.keeper = keeper
        self.holders = holders
    }

    /// How many things are directly in this location. Locations inside it are not counted.
    func count(in id: UUID) -> Int { holders.reduce(0) { $0 + $1.things(in: id).count } }

    func put(_ location: Location) { keeper.put(location) }

    /// Notes that something was put here just now.
    func use(_ id: UUID?, at date: Date = .now) {
        guard var location = list[id] else { return }
        location.used = date
        keeper.put(location)
    }

    /// Things in it go to `other`, or to no location. Locations in it move out one step, to
    /// wherever this one was. Gives back a way to undo all of it.
    @discardableResult
    func remove(_ id: UUID, movingThingsTo other: UUID? = nil) -> @MainActor () -> Void {
        guard let location = list[id] else { return {} }
        let target = other == id ? nil : list[other]?.id
        let moved = holders.map { ($0, $0.things(in: id)) }
        let places = moved.flatMap { holder, things in things.compactMap { thing in holder.place(of: thing).map { (thing, $0) } } }
        let inner = list.locations(in: id).map(\.id)
        for (holder, things) in moved { holder.move(things, to: target) }
        inside(inner, are: location.inside)
        keeper.remove(id)
        return { [self] in
            keeper.put(location)
            inside(inner, are: id)
            // Only what is still where the deletion put it. Anything moved since stays put.
            for (holder, things) in moved {
                let here = target.map { Set(holder.things(in: $0)) }
                holder.move(things.filter { here?.contains($0) ?? !holder.isPlaced($0, in: list) }, to: id)
            }
            // Then back to their spots.
            restore(places.map { thing, old in Move(thing: thing, from: old, to: Place(id)) })
        }
    }

    private func inside(_ ids: [UUID], are parent: UUID?) {
        for id in ids {
            guard var location = keeper[id], list.canPut(id, inside: parent) else { continue }
            location.inside = parent
            keeper.put(location)
        }
    }
}

private extension LocationHolder {
    /// True if the thing is in any location that exists.
    func isPlaced(_ thing: UUID, in list: LocationList) -> Bool {
        list.all.contains { things(in: $0.id).contains(thing) }
    }
}

extension LocationBook {
    /// Something deleted comes back where it was. If its spot was filled since, by anything at all,
    /// it comes back to the box without one.
    func putBack<Item: Stored>(_ item: Item, in keeper: ItemKeeper<Item>) {
        var back = item
        if back.spot != nil, occupant(of: back.place, besides: back.id) != nil { back.spot = nil }
        keeper.put(back)
    }
}
