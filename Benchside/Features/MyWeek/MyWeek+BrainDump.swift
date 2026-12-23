import Foundation

extension MyWeek {
    /// What is being typed and is not saved as a note yet.
    static let dumpDraftKey = "week.dump.draft"

    /// The one function for typed and spoken words alike. It saves them exactly as they are, as a note,
    /// and says which one, to open `SortView` with. Nothing is sorted yet. Nil only if they are blank.
    @discardableResult func brainDump(_ words: String) -> LogEntry.ID? { log.writeNote(words, tags: [.dump]) }

    /// Newest first.
    var dumps: [LogEntry] { log.notes.filter { $0.note?.tags.contains(.dump) == true } }

    /// The note that was made from a line of a dump, if there is one.
    func piece(of dump: LogEntry.ID, line: String) -> LogEntry? {
        let origin = NoteMark.Origin(id: dump, words: line)
        return log.notes.first { mark($0.id).origin == origin }
    }

    /// Files a line, changes what it was filed as, or takes it out again with nil. The dump keeps its
    /// own words either way.
    func sort(_ line: String, of dump: LogEntry.ID, as kind: LineKind?) {
        if let piece = piece(of: dump, line: line) {
            if let kind {
                log.editNote(piece.id, text: piece.note?.text ?? line, tags: kind.tags)
            } else {
                log.remove(piece.id)
            }
            return
        }
        guard let kind, let text = log.entry(dump)?.note?.text, BrainDump.lines(text).contains(line),
            let id = log.writeNote(line, tags: kind.tags, in: log.session(with: dump)?.id) else { return }
        setOrigin(id, .init(id: dump, words: line))
    }
}
