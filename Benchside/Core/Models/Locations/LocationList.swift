import Foundation

/// Questions about the whole list of locations. A damaged file could hold a loop or point to a
/// location that is gone, so nothing here assumes that it cannot.
struct LocationList: Hashable, Sendable {
    struct Line: Identifiable, Hashable, Sendable {
        let location: Location
        /// How many locations it is inside.
        let depth: Int
        var id: UUID { location.id }
    }

    let all: [Location]

    init(_ all: [Location] = []) { self.all = all }

    subscript(id: UUID?) -> Location? { id.flatMap { id in all.first { $0.id == id } } }

    /// The location itself, then the one it is in, and so on outward.
    func path(to id: UUID?) -> [Location] {
        var path: [Location] = []
        var next = self[id]
        while let location = next, !path.contains(where: { $0.id == location.id }) {
            path.append(location)
            next = self[location.inside]
        }
        return path
    }

    /// "Box A, Freezer 2". Nil if there is no such location, which reads the same as none.
    func label(_ id: UUID?) -> String? {
        let names = path(to: id).map(\.name)
        return names.isEmpty ? nil : names.joined(separator: ", ")
    }

    /// "C4, Box A, Freezer 2". A spot that the location does not have is left out.
    func label(_ place: Place) -> String? {
        label(place.location).map { name in spot(of: place).map { "\($0.name), \(name)" } ?? name }
    }

    /// "Freezer 2 > Box A > C4", from the outside in. For reading, not for VoiceOver.
    func trail(_ place: Place) -> String {
        (path(to: place.location).reversed().map(\.name) + [spot(of: place)?.name].compactMap(\.self)).joined(separator: " > ")
    }

    /// The spot, if its location has one like it.
    func spot(of place: Place) -> Well? {
        place.spot.flatMap { self[place.location]?.grid?.contains($0) == true ? $0 : nil }
    }

    /// The locations directly in this one, by name.
    func locations(in id: UUID) -> [Location] { all.filter { $0.inside == id }.sorted(by: Self.byName) }

    /// Every location once, each followed by the ones inside it.
    var outline: [Line] {
        var lines: [Line] = []
        var seen: Set<UUID> = []
        func add(_ location: Location, _ depth: Int) {
            guard seen.insert(location.id).inserted else { return }
            lines.append(Line(location: location, depth: depth))
            for inner in locations(in: location.id) { add(inner, depth + 1) }
        }
        for location in all.sorted(by: Self.byName) where self[location.inside] == nil { add(location, 0) }
        // Only a loop leaves any over.
        for location in all.sorted(by: Self.byName) { add(location, 0) }
        return lines
    }

    /// The ones used last, newest first.
    func recent(_ count: Int) -> [Location] {
        let used = all.compactMap { location in location.used.map { (location, $0) } }
        return used.sorted { $0.1 > $1.1 }.prefix(count).map(\.0)
    }

    /// All with this name, whatever they are in. Two freezers can each have a box A.
    func named(_ name: String) -> [Location] { all.filter { Location.isSameName($0.name, name) } }

    /// False if a location would end up inside itself, directly or through others.
    func canPut(_ id: UUID, inside other: UUID?) -> Bool { !path(to: other).contains { $0.id == id } }

    private static func byName(_ a: Location, _ b: Location) -> Bool {
        a.name.lowercased().localizedStandardCompare(b.name.lowercased()) == .orderedAscending
    }
}
