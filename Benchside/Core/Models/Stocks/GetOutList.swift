import Foundation

/// What to get out for a protocol, by where it is kept. Everything in one freezer is together, box by
/// box, so one trip covers it.
struct GetOutList: Hashable, Sendable {
    struct Row: Identifiable, Hashable, Sendable {
        let material: Material
        /// The saved bottles that clearly are this.
        let fits: [Stock]
        /// The one that was picked, or the only one there is. Nil if a person has to choose.
        let bottle: Stock?
        var id: Material.ID { material.id }
    }

    struct Group: Identifiable, Hashable, Sendable {
        enum Kind: Hashable, Sendable {
            /// Several bottles fit, so nobody knows yet where to go.
            case choose
            /// The outermost location, such as a freezer.
            case place(Location)
            /// Saved, without a location.
            case noPlace
            case notSaved
        }
        let kind: Kind
        let rows: [Row]
        var id: Kind { kind }
    }

    let groups: [Group]

    /// Locations come in the order of the list of locations. The app does not know the room.
    init(
        materials: [Material], picks: [Material.ID: Stock.ID], shelf: [Stock], places: LocationList, fits: (Material) -> [Stock]
    ) {
        let order = Dictionary(places.outline.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
        var found: [Group.Kind: [Row]] = [:]
        var roots: [Location] = []
        for material in materials {
            let fitting = fits(material)
            let picked = picks[material.id].flatMap { id in shelf.first { $0.id == id } }
            let row = Row(material: material, fits: fitting, bottle: picked ?? (fitting.count == 1 ? fitting[0] : nil))
            let kind: Group.Kind
            if let bottle = row.bottle {
                if let root = places.path(to: bottle.location).last {
                    if !roots.contains(where: { $0.id == root.id }) { roots.append(root) }
                    kind = .place(root)
                } else {
                    kind = .noPlace
                }
            } else {
                kind = fitting.isEmpty ? .notSaved : .choose
            }
            found[kind, default: []].append(row)
        }
        func isBefore(_ a: Row, _ b: Row) -> Bool {
            func key(_ row: Row) -> (Int, Int, Int) {
                let spot = row.bottle.flatMap { places.spot(of: $0.place) }
                return (row.bottle?.location.flatMap { order[$0] } ?? 0, spot?.row ?? -1, spot?.column ?? -1)
            }
            return key(a) < key(b)
        }
        let kinds = [.choose] + roots.sorted { order[$0.id] ?? 0 < order[$1.id] ?? 0 }.map(Group.Kind.place) + [.noPlace, .notSaved]
        groups = kinds.compactMap { kind in
            guard let rows = found[kind] else { return nil }
            if case .place = kind { return Group(kind: kind, rows: rows.sorted(by: isBefore)) }
            return Group(kind: kind, rows: rows)
        }
    }

    var rows: [Row] { groups.flatMap(\.rows) }
    /// False for someone who saves no bottles, or none of these.
    var hasBottles: Bool { rows.contains { !$0.fits.isEmpty || $0.bottle != nil } }
}
