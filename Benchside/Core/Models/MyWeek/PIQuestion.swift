import Foundation

/// A note tagged as a question, with what became of it and what was going on at the time.
struct PIQuestion: Identifiable, Hashable, Sendable {
    let entry: LogEntry
    let mark: NoteMark
    /// Nil if it was written outside a session.
    let session: Session?

    var id: UUID { entry.id }
    var words: String { entry.note?.text ?? "" }

    /// The last thing in the record before the question that is not a note, such as a step.
    var justBefore: LogEntry? {
        session?.entries.prefix { $0.id != entry.id }.last { !$0.isNote }
    }
}
