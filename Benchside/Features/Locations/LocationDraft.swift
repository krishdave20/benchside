import Foundation

/// A location that is being typed in. No views, so tests reach it.
struct LocationDraft: Equatable, Identifiable {
    enum Problem: Error, Hashable {
        case noName
        /// The same name in the same place.
        case twin
        /// It would end up inside itself.
        case loop
    }

    let id: UUID
    var name = ""
    var inside: UUID?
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
        isNew = false
    }

    func location(in list: LocationList) throws -> Location {
        guard let name = name.nilIfBlank else { throw Problem.noName }
        // A parent that has been deleted counts as none.
        let parent = list[inside]?.id
        guard list.canPut(id, inside: parent) else { throw Problem.loop }
        let hasTwin = list.named(name).contains { $0.id != id && list[$0.inside]?.id == parent }
        guard !hasTwin else { throw Problem.twin }
        return Location(id: id, name: name, inside: parent, used: list[id]?.used)
    }
}
