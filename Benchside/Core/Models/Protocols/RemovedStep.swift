import Foundation

/// A step that was just deleted, and where it was.
struct RemovedStep<Step: Identifiable & Hashable>: Hashable where Step.ID == UUID {
    let step: Step
    let index: Int
    /// New for each deletion, so deleting the same step twice starts the time again.
    let id = UUID()

    /// Nil if there is no such step.
    static func take(_ id: UUID, from steps: inout [Step]) -> RemovedStep? {
        guard let index = steps.firstIndex(where: { $0.id == id }) else { return nil }
        return RemovedStep(step: steps.remove(at: index), index: index)
    }

    /// Back where it was, or at the end if the list is shorter now.
    func putBack(into steps: inout [Step]) {
        guard !steps.contains(where: { $0.id == step.id }) else { return }
        steps.insert(step, at: min(index, steps.count))
    }
}
