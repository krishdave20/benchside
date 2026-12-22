extension ProtocolRun {
    /// The protocol with this run's edits in it: changed, added and moved steps. Repeats,
    /// skips and notes belong to the run, so they are left out. A change made on a repeat
    /// counts as a change to the step.
    var editedContent: ProtocolContent {
        var content = original
        content.steps = steps.filter { !$0.isRepeat }.map { first in
            steps.last { $0.step.id == first.step.id }?.step ?? first.step
        }
        return content
    }

    var hasEdits: Bool { editedContent != original }

    /// This run's edits as a separate protocol. The original stays as it is.
    func copyWithEdits(named name: String) throws -> BenchProtocol {
        var content = editedContent
        content.name = name
        return try BenchProtocol(content)
    }
}

extension String {
    var nilIfBlank: String? { isBlank ? nil : trimmed }
}
