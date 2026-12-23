import Foundation

/// A location that is being typed in. No views, so tests reach it.
struct LocationDraft: Equatable, Identifiable {
    enum Problem: Error, Hashable {
        case noName
        /// The same name in the same place.
        case twin
        /// It would end up inside itself.
        case loop
        /// Things are in spots that would be gone. In order, so the first can be named.
        case losesSpots([Well])
    }

    let id: UUID
    var name = ""
    var inside: UUID?
    var kind: LocationKind?
    var grid: GridShape?
    let isNew: Bool

    init(name: String = "", inside: UUID? = nil) {
        id = UUID()
        self.name = name
        self.inside = inside
        isNew = true
    }

    init(_ location: Location) {
        id = location.id
        name = location.name
        inside = location.inside
        kind = location.kind
        grid = location.grid
        isNew = false
    }

    /// `filled` are the spots in use now. A new size has to keep all of them.
    func location(in list: LocationList, filled: Set<Well> = []) throws -> Location {
        guard let name = name.nilIfBlank else { throw Problem.noName }
        // A parent that has been deleted counts as none.
        let parent = list[inside]?.id
        guard list.canPut(id, inside: parent) else { throw Problem.loop }
        let hasTwin = list.named(name).contains { $0.id != id && list[$0.inside]?.id == parent }
        guard !hasTwin else { throw Problem.twin }
        let grid = kind?.hasSpots == true ? grid : nil
        let lost = filled.filter { grid?.contains($0) != true }
        guard lost.isEmpty else { throw Problem.losesSpots(lost.sorted { ($0.row, $0.column) < ($1.row, $1.column) }) }
        return Location(id: id, name: name, inside: parent, used: list[id]?.used, kind: kind, grid: grid)
    }
}

extension Location {
    /// True until the person has said what it is. Locations from before kinds existed start like
    /// this, and nothing else tells their owner that a box can have a diagram.
    var asksKind: Bool { kind == nil }
}
