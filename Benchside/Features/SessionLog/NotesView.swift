import SwiftUI

/// Notes from every session, and the ones written between them.
struct NotesView: View {
    @State private var isWriting = false
    @State private var tag: Note.Tag?
    @Environment(SessionLog.self) private var log

    private var shown: [LogEntry] {
        guard let tag else { return log.notes }
        return log.notes.filter { $0.note?.tags.contains(tag) == true }
    }

    var body: some View {
        List {
            if log.notes.isEmpty {
                EmptyPage(title: "notes.empty.title", detail: "notes.empty.body", labware: .clipboard) {}
            }
            if !log.notes.isEmpty {
                Picker(Copy.text("notes.show"), selection: $tag) {
                    Text(Copy.text("notes.all")).tag(Note.Tag?.none)
                    ForEach(Note.Tag.allCases, id: \.self) { Text(Copy.text("note.tag.\($0.rawValue)")).tag(Optional($0)) }
                }
                .tint(Look.accent)
                .onSheet()
            }
            if shown.isEmpty, !log.notes.isEmpty {
                Text(Copy.text("notes.none")).foregroundStyle(Look.faintInk).onPage()
            }
            if !shown.isEmpty { SheetTitle(tag.map { "note.tag.\($0.rawValue)" } ?? "notes.all") }
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, entry in
                EntryRow(entry: entry, showsDay: true).onSheet(row: index, of: shown.count)
            }
        }
        .notebookList()
        .navigationTitle(Copy.text("home.notes"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { isWriting = true } label: { Label(Copy.text("home.write"), systemImage: "square.and.pencil") }
            }
        }
        .sheet(isPresented: $isWriting) { NoteSheet() }
    }
}
