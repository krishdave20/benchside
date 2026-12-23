import Foundation

/// What happened to a note since it was written: ticked off, answered. It has the id of its note.
///
/// It is kept in a file of its own, so the note keeps the format it always had, and a note that is
/// deleted and put back finds its answer again.
///
/// Saved as JSON under these names. New properties have to be optional.
struct NoteMark: Identifiable, Hashable, Codable, Sendable {
    let id: LogEntry.ID
    /// Nil while it is still open.
    var doneAt: Date?
    /// What the PI said, in the words of whoever wrote it down.
    var answer: String?

    init(id: LogEntry.ID) { self.id = id }

    var isDone: Bool { doneAt != nil }
    /// Nothing worth saving.
    var isEmpty: Bool { self == NoteMark(id: id) }
}
