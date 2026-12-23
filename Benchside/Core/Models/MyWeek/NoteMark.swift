import Foundation

/// What happened to a note since it was written: ticked off, answered. It has the id of its note.
///
/// It is kept in a file of its own, so the note keeps the format it always had, and a note that is
/// deleted and put back finds its answer again.
///
/// Saved as JSON under these names. New properties have to be optional.
struct NoteMark: Identifiable, Hashable, Codable, Sendable {
    /// What a note was made from, such as the answer to a question.
    struct Origin: Hashable, Codable, Sendable {
        /// A note or a meeting.
        let id: UUID
        /// The exact words it was made from.
        let words: String
    }

    let id: LogEntry.ID
    /// Nil while it is still open.
    var doneAt: Date?
    /// What the PI said, in the words of whoever wrote it down.
    var answer: String?
    /// Nil for a note that was written on its own.
    var origin: Origin?

    init(id: LogEntry.ID) { self.id = id }

    var isDone: Bool { doneAt != nil }
    /// Nothing worth saving.
    var isEmpty: Bool { self == NoteMark(id: id) }
}
