import SwiftUI

enum NotebookPage: Hashable {
    case session(Session.ID)
    case calculation(LoggedCalculation)
    case notes
}

extension View {
    func notebookPages() -> some View {
        navigationDestination(for: NotebookPage.self) { page in
            switch page {
            case .session(let id): SessionView(id: id)
            case .notes: NotesView()
            case .calculation(let made):
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        RecordView(record: made.record, reagent: made.reagent)
                        if let bottle = made.bottle { Text(Copy.text("entry.bottle", bottle.name)) }
                    }
                    .sketchCard()
                    .padding(20)
                }
                .background { PageBackground() }
                .foregroundStyle(Look.ink)
            }
        }
    }
}

/// The Notebook tab: this session, the ones before it, and the notes.
struct NotebookView: View {
    @State private var toDelete: Session?
    @Environment(SessionLog.self) private var log
    private let text = SessionText()

    var body: some View {
        NavigationStack {
            List {
                LogNotice().onPage()
                NavigationLink(value: NotebookPage.notes) {
                    Label {
                        Text(Copy.text("home.notes")).font(.system(.title3, design: .rounded, weight: .semibold))
                    } icon: {
                        Image(systemName: "pencil").foregroundStyle(Look.accent)
                    }
                    .badge(log.notes.count)
                    .frame(minHeight: 44)
                }
                .onSheet(row: 0, of: 2)
                MyWeekLink().onSheet(row: 1, of: 2)
                if let session = log.current {
                    SheetTitle("notebook.now")
                    row(session).onSheet()
                }
                if !log.past.isEmpty {
                    SheetTitle("home.past")
                    ForEach(Array(log.past.enumerated()), id: \.element.id) { index, session in
                        row(session).onSheet(row: index, of: log.past.count)
                    }
                } else if !log.isInSession {
                    EmptyPage(name: "notebook", labware: .plate).frame(maxWidth: .infinity).onPage()
                }
            }
            .notebookList()
            .navigationTitle(Copy.text("tab.notebook"))
            .askToDelete($toDelete)
            .notebookPages()
        }
    }

    private func row(_ session: Session) -> some View {
        NavigationLink(value: NotebookPage.session(session.id)) {
            VStack(alignment: .leading, spacing: 4) {
                Text(session.title ?? text.moment(session.startedAt)).font(.system(.headline, design: .serif))
                if session.title != nil { Text(text.moment(session.startedAt)).font(.subheadline) }
                Text("\(text.duration(session.duration(at: .now))), \(text.count("session.entries", session.entries.count))")
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(Look.faintInk)
                    .accessibilityLabel(
                        "\(text.duration(session.duration(at: .now), spoken: true)), \(text.count("session.entries", session.entries.count))")
            }
            .padding(.vertical, 4)
        }
        .swipeActions {
            // Not marked as destructive: that would take the row away before anyone has said yes.
            Button { toDelete = session } label: { Label(Copy.text("entry.delete"), systemImage: "trash") }.tint(.red)
        }
    }
}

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
                EmptyPage(name: "notes", labware: .clipboard)
                    .frame(maxWidth: .infinity)
                    .onPage()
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

/// Said wherever the record is shown, because it changes what someone writes down on paper.
struct LogNotice: View {
    @Environment(SessionLog.self) private var log

    var body: some View {
        if log.isNotSaved { label(Copy.text("log.notSaved")) }
        if log.unreadable > 0 { label(SessionText().count("log.unreadable", log.unreadable)) }
    }

    private func label(_ words: String) -> some View {
        Label(words, systemImage: "exclamationmark.triangle.fill").symbolRenderingMode(.multicolor).font(.callout)
    }
}

private struct EmptyPage: View {
    let name: String
    let labware: Labware.Kind

    var body: some View {
        VStack(spacing: 14) {
            Labware(kind: labware, mood: .asleep).frame(height: 150).lands()
            Text(Copy.text("\(name).empty.title")).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
            Text(Copy.text("\(name).empty.body")).foregroundStyle(Look.faintInk)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Look.ink)
        .padding(.vertical, 20)
    }
}

/// A heading between two sheets.
struct SheetTitle: View {
    let key: String
    init(_ key: String) { self.key = key }

    var body: some View {
        Text(Copy.text(key)).font(Look.title(.title2)).accessibilityAddTraits(.isHeader).onPage()
    }
}

extension View {
    func notebookList() -> some View { inkList().undoBar() }
}
