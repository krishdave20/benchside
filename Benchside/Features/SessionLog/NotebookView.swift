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
    @Environment(SessionLog.self) private var log
    private let text = SessionText()

    var body: some View {
        NavigationStack {
            List {
                LogNotice().listRowBackground(Look.card)
                Section {
                    NavigationLink(value: NotebookPage.notes) {
                        Label(Copy.text("home.notes"), systemImage: "pencil")
                            .badge(log.notes.count)
                            .frame(minHeight: 44)
                    }
                }
                .listRowBackground(Look.card)
                if let session = log.current {
                    Section(Copy.text("notebook.now")) { row(session) }.listRowBackground(Look.card)
                }
                if !log.past.isEmpty {
                    Section(Copy.text("home.past")) { ForEach(log.past) { row($0) } }.listRowBackground(Look.card)
                } else if !log.isInSession {
                    EmptyPage(name: "notebook", labware: .plate)
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
            }
            .notebookList()
            .navigationTitle(Copy.text("tab.notebook"))
            .notebookPages()
        }
    }

    private func row(_ session: Session) -> some View {
        NavigationLink(value: NotebookPage.session(session.id)) {
            VStack(alignment: .leading, spacing: 4) {
                Text(text.moment(session.startedAt)).font(.system(.headline, design: .serif))
                Text("\(text.duration(session.duration(at: .now))), \(text.count("session.entries", session.entries.count))")
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(Look.faintInk)
                    .accessibilityLabel(
                        "\(text.duration(session.duration(at: .now), spoken: true)), \(text.count("session.entries", session.entries.count))")
            }
            .padding(.vertical, 4)
        }
    }
}

/// One session from start to end.
struct SessionView: View {
    let id: Session.ID
    @Environment(SessionLog.self) private var log
    private let text = SessionText()

    var body: some View {
        List {
            if let session = log[id] {
                Section { SessionCounts(session: session) }.listRowBackground(Look.card)
                Section(Copy.text("session.timeline")) {
                    if session.entries.isEmpty { Text(Copy.text("session.nothing")).foregroundStyle(Look.faintInk) }
                    ForEach(session.entries) { EntryRow(entry: $0) }
                }
                .listRowBackground(Look.card)
            }
        }
        .notebookList()
        .navigationTitle(log[id].map { text.moment($0.startedAt) } ?? "")
        .navigationBarTitleDisplayMode(.inline)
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
                    .listRowBackground(Color.clear)
            }
            if !log.notes.isEmpty {
                Picker(Copy.text("notes.show"), selection: $tag) {
                    Text(Copy.text("notes.all")).tag(Note.Tag?.none)
                    ForEach(Note.Tag.allCases, id: \.self) { Text(Copy.text("note.tag.\($0.rawValue)")).tag(Optional($0)) }
                }
                .tint(Look.accent)
                .listRowBackground(Look.card)
            }
            if shown.isEmpty, !log.notes.isEmpty {
                Text(Copy.text("notes.none")).foregroundStyle(Look.faintInk).listRowBackground(Look.card)
            }
            ForEach(shown) { EntryRow(entry: $0, showsDay: true) }.listRowBackground(Look.card)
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

struct EntryRow: View {
    let entry: LogEntry
    var showsDay = false
    private let text = SessionText()

    var body: some View {
        if case .calculation(let made) = entry.content {
            NavigationLink(value: NotebookPage.calculation(made)) { label }
        } else {
            label
        }
    }

    private var label: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: text.symbol(entry.content)).foregroundStyle(Look.accent).frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(text.title(entry.content)).font(.body.weight(entry.isNote ? .regular : .semibold))
                if let detail = text.detail(entry.content) { Text(detail) }
                Text(time).font(.footnote).foregroundStyle(Look.faintInk)
            }
            .monospacedDigit()
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            [text.title(entry.content), text.detail(entry.content, spoken: true), time].compactMap(\.self).joined(separator: ". "))
    }

    private var time: String { showsDay ? text.moment(entry.at) : entry.at.formatted(date: .omitted, time: .shortened) }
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
            Labware(kind: labware, mood: .asleep).frame(height: 150)
            Text(Copy.text("\(name).empty.title")).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
            Text(Copy.text("\(name).empty.body")).foregroundStyle(Look.faintInk)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Look.ink)
        .padding(.vertical, 20)
    }
}

private extension View {
    func notebookList() -> some View {
        foregroundStyle(Look.ink)
            .scrollContentBackground(.hidden)
            .background { PageBackground() }
    }
}
