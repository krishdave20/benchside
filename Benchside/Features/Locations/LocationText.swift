import Foundation

/// Words for locations.
struct LocationText {
    func problem(_ problem: LocationDraft.Problem) -> String {
        switch problem {
        case .noName: Copy.text("place.problem.noName")
        case .twin: Copy.text("place.problem.twin")
        case .loop: Copy.text("place.problem.loop")
        case .losesSpots(let spots):
            spots.count == 1
                ? Copy.text("place.problem.losesSpot", spots[0].name)
                : Copy.text("place.problem.losesSpots", spots.first?.name ?? "", String(spots.count - 1))
        }
    }

    func notice(_ notice: ItemKeeper<Location>.Notice) -> String {
        switch notice {
        case .notSaved: Copy.text("place.notice.notSaved")
        case .unreadable(let count): Copy.text("place.notice.unreadable", String(count))
        }
    }

    /// How many things are in it, for the list.
    func count(_ count: Int) -> String {
        count == 1 ? Copy.text("place.count.one") : Copy.text("place.count.other", String(count))
    }

    /// "9 × 9"
    func size(_ grid: GridShape) -> String { "\(grid.rows) × \(grid.columns)" }
    func spokenSize(_ grid: GridShape) -> String {
        Copy.text("place.size.spoken", String(grid.rows), String(grid.columns))
    }

    /// "C4, Kan", or "C5, empty"
    func spot(_ well: Well, holding name: String?) -> String { "\(well.name), \(name ?? Copy.text("place.spot.empty"))" }

    func taken(_ well: Well?, by name: String) -> String { Copy.text("place.spot.taken", name, well?.name ?? "") }

    /// Says what happens to the one that is there now.
    func trade(swaps: Bool, other: String) -> String {
        swaps ? Copy.text("place.spot.swap") : Copy.text("place.spot.replace", other)
    }

    /// Asked before a location with something in it is deleted.
    func deleteMessage(things: Int, inner: Int, hasSpots: Bool = false) -> String {
        let first = things == 0 ? nil : things == 1
            ? Copy.text("place.delete.things.one") : Copy.text("place.delete.things.other", String(things))
        let second = inner == 0 ? nil : inner == 1
            ? Copy.text("place.delete.inner.one") : Copy.text("place.delete.inner.other", String(inner))
        let third = things > 0 && hasSpots ? Copy.text("place.delete.spots") : nil
        return [first, third, second].compactMap(\.self).joined(separator: " ")
    }
}
