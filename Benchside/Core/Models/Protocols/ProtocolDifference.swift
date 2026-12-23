import Foundation

/// One way two versions of a protocol differ.
enum ProtocolDifference: Hashable, Sendable {
    case name(from: String, to: String)
    case notes
    case materials
    case added(ProtocolStep)
    case removed(ProtocolStep)
    case changed(from: ProtocolStep, to: ProtocolStep)
    /// The steps both have come in another order.
    case order
}

extension ProtocolContent {
    /// How this differs from an older version. A step keeps its ID when it is edited, so a step
    /// with new words is a change, and not one step gone and another one added.
    func differences(from old: ProtocolContent) -> [ProtocolDifference] {
        var found: [ProtocolDifference] = []
        if name != old.name { found.append(.name(from: old.name, to: name)) }
        if notes != old.notes { found.append(.notes) }
        if materials != old.materials { found.append(.materials) }
        for step in steps {
            guard let before = old.steps.first(where: { $0.id == step.id }) else {
                found.append(.added(step))
                continue
            }
            if before != step { found.append(.changed(from: before, to: step)) }
        }
        let now = Set(steps.map(\.id))
        let then = Set(old.steps.map(\.id))
        found += old.steps.filter { !now.contains($0.id) }.map { .removed($0) }
        if steps.map(\.id).filter(then.contains) != old.steps.map(\.id).filter(now.contains) { found.append(.order) }
        return found
    }
}
