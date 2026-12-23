import Foundation

/// Finds the locations that pasted text names, among the saved ones and the ones made on the way.
struct PastePlaces {
    enum Found: Hashable {
        case one(UUID)
        case several
        case none
    }

    private(set) var list: LocationList
    /// Outer ones first, so each is saved after what it is in.
    private(set) var new: [Location] = []
    private(set) var missing: [String] = []
    let adds: Bool

    init(_ list: LocationList, adds: Bool) {
        self.list = list
        self.adds = adds
    }

    mutating func add(_ location: Location) { list = LocationList(list.all + [location]) }

    /// Only a whole name counts, whatever its capitals and spaces. "Freezer 2 > Box A" and "Box A,
    /// Freezer 2" say where the box is. A name that fits two locations is a question.
    func find(_ text: String) -> Found {
        if let found = one(of: list.named(text)) { return found }
        let steps = Self.steps(text)
        if steps.count > 1 { return one(of: inside(steps)) ?? .none }
        let parts = text.components(separatedBy: ",").compactMap(\.nilIfBlank)
        guard parts.count > 1 else { return .none }
        // People write it from either end.
        return one(of: Array(Set(inside(parts) + inside(parts.reversed())))) ?? .none
    }

    /// The same, and makes what is missing if the person wants that.
    mutating func findOrMake(_ text: String) -> UUID? {
        switch find(text) {
        case .one(let id): return id
        case .several: return nil
        case .none:
            // Only ">" says for sure which one is outside.
            let steps = Self.steps(text)
            var inside: UUID?
            for index in steps.indices {
                let path = steps[...index].joined(separator: " > ")
                if case .one(let id) = find(path) { inside = id; continue }
                if case .several = find(path) { return nil }
                if !missing.contains(where: { Location.isSameName($0, path) }) { missing.append(path) }
                guard adds else { return nil }
                let location = Location(name: steps[index], inside: inside)
                new.append(location)
                add(location)
                inside = location.id
            }
            return inside
        }
    }

    /// "Box A, C4" for a box that has such a spot.
    func spot(_ text: String) -> Place? {
        guard let match = text.wholeMatch(of: /(.+?)[\s,:>\-]+([A-Pa-p]\d{1,2})/), let well = PasteSheet.well(String(match.2)),
            case .one(let id) = find(String(match.1)), list[id]?.grid?.contains(well) == true
        else { return nil }
        return Place(id, well)
    }

    private func one(of found: [Location]) -> Found? { found.isEmpty ? nil : found.count == 1 ? .one(found[0].id) : .several }

    /// Locations with the last name that are inside all the others.
    private func inside(_ names: [String]) -> [Location] {
        guard let last = names.last else { return [] }
        return list.named(last).filter { location in
            let path = list.path(to: location.inside)
            return names.dropLast().allSatisfy { name in path.contains { Location.isSameName($0.name, name) } }
        }
    }

    private static func steps(_ text: String) -> [String] {
        text.split { ">\u{203A}\u{2192}".contains($0) }.compactMap { String($0).nilIfBlank }
    }
}
