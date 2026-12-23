import SwiftUI

/// The Notes divider: to-dos and the brain dump, then the notes from every session and the ones
/// written between them, in one of three orders.
struct NotesView: View {
    enum Order: String, CaseIterable { case recent, topics, kind }

    @State private var tag: Note.Tag?
    @AppStorage("notesOrder") private var order = Order.recent
    @Environment(SessionLog.self) private var log
    @Environment(TopicBook.self) private var topics
    @Environment(MyWeek.self) private var week

    private var shown: [LogEntry] {
        guard let tag else { return log.notes }
        return log.notes.filter { $0.note?.tags.contains(tag) == true }
    }

    var body: some View {
        let shown = shown
        List {
            LogNotice().onPage()
            NavigationLink { ToDosView() } label: {
                WeekRow(title: Copy.text("week.toDos"), symbol: "checklist", count: week.openToDos.count)
            }
            .onSheet(row: 0, of: 2)
            NavigationLink { BrainDumpView() } label: { WeekRow(title: Copy.text("week.dump"), symbol: "cloud.rain") }
                .onSheet(row: 1, of: 2)
            if log.notes.isEmpty {
                EmptyPage(title: "notes.empty.title", detail: "notes.empty.body", labware: .clipboard) {}
            } else {
                Wrap(spacing: 20, lineSpacing: 0, isCentered: false) {
                    QuietMenu("notebook.order", value: $order, choices: Order.allCases) {
                        Copy.text("notebook.order.\($0.rawValue)")
                    }
                    QuietMenu("notes.show", value: $tag, choices: [nil] + Note.Tag.allCases.map(Optional.some)) { tag in
                        Copy.text(tag.map { "note.tag.\($0.rawValue)" } ?? "notes.all")
                    }
                }
                .onPage()
                if shown.isEmpty { Text(Copy.text("notes.none")).foregroundStyle(Look.faintInk).onPage() }
                switch order {
                case .recent: NoteRows(notes: shown, showsTopic: true)
                case .topics: byTopic(shown)
                case .kind: byKind(shown)
                }
            }
        }
        .inkList(drawsPaper: false)
    }

    @ViewBuilder private func byTopic(_ shown: [LogEntry]) -> some View {
        let filing = topics.filing
        let groups = Dictionary(grouping: shown) { filing.topic(of: $0) }
        ForEach(topics.list.outline) { topic in
            if let notes = groups[topic.id] {
                SheetTitle(words: topics.list.label(topic.id) ?? topic.name)
                NoteRows(notes: notes)
            }
        }
        if let loose = groups[nil] {
            SheetTitle("topic.loose")
            NoteRows(notes: loose)
        }
    }

    @ViewBuilder private func byKind(_ shown: [LogEntry]) -> some View {
        let groups = Dictionary(grouping: shown, by: NoteKind.init)
        ForEach(NoteKind.allCases, id: \.self) { kind in
            if let notes = groups[kind] {
                SheetTitle(kind.title)
                NoteRows(notes: notes, showsTopic: true)
            }
        }
    }
}

extension NoteKind {
    /// The words on its heading, which are the ones on its tag.
    var title: String {
        switch self {
        case .plain, .calculation: "notes.kind.\(rawValue)"
        case .question, .toDo, .idea, .dayEnd, .dump: "note.tag.\(rawValue)"
        }
    }
}

/// Notes on one sheet.
struct NoteRows: View {
    let notes: [LogEntry]
    var showsTopic = false
    @Environment(TopicBook.self) private var topics

    var body: some View {
        // Asked once for all rows, since it looks through every session.
        let filing = showsTopic ? topics.filing : nil
        ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
            EntryRow(entry: note, showsDay: true, topic: topics.list.label(filing?.topic(of: note)))
                .onSheet(row: index, of: notes.count)
        }
    }
}
