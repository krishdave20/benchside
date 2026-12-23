import Foundation

/// Something that more than one protocol of the day asks for, so it may only have to be made once.
///
/// It goes by the name. Two things with one name can still differ, so amounts are shown as written
/// and never added up.
struct SharedWork: Hashable, Sendable {
    enum Kind: Hashable, Sendable { case material, step }

    struct Use: Hashable, Sendable {
        /// The protocol.
        let id: UUID
        /// Nil for a step.
        let material: Material?
    }

    struct Source: Sendable {
        let id: UUID
        let materials: [Material]
        let steps: [String]
    }

    let kind: Kind
    /// As the first protocol spells it.
    let name: String
    let uses: [Use]

    static func find(in sources: [Source]) -> [SharedWork] {
        let materials = sources.flatMap { source in source.materials.map { ($0.name, Use(id: source.id, material: $0)) } }
        let steps = sources.flatMap { source in source.steps.map { ($0, Use(id: source.id, material: nil)) } }
        return shared(.material, materials) + shared(.step, steps)
    }

    private static func shared(_ kind: Kind, _ all: [(name: String, use: Use)]) -> [SharedWork] {
        var order: [String] = []
        var found: [String: (name: String, uses: [Use])] = [:]
        for (name, use) in all {
            let plain = name.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
            if found[plain] == nil { order.append(plain) }
            var entry = found[plain] ?? (name.trimmed, [])
            // The same step twice in one protocol is not something to batch.
            if use.material != nil || !entry.uses.contains(use) { entry.uses.append(use) }
            found[plain] = entry
        }
        return order.compactMap { found[$0] }.filter { Set($0.uses.map(\.id)).count > 1 }
            .map { SharedWork(kind: kind, name: $0.name, uses: $0.uses) }
    }
}
