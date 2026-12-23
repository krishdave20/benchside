import Foundation

/// Words for locations.
struct LocationText {
    func problem(_ problem: LocationDraft.Problem) -> String {
        switch problem {
        case .noName: Copy.text("place.problem.noName")
        case .twin: Copy.text("place.problem.twin")
        case .loop: Copy.text("place.problem.loop")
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

    /// Asked before a location with something in it is deleted.
    func deleteMessage(things: Int, inner: Int) -> String {
        let first = things == 0 ? nil : things == 1
            ? Copy.text("place.delete.things.one") : Copy.text("place.delete.things.other", String(things))
        let second = inner == 0 ? nil : inner == 1
            ? Copy.text("place.delete.inner.one") : Copy.text("place.delete.inner.other", String(inner))
        return [first, second].compactMap(\.self).joined(separator: " ")
    }
}
