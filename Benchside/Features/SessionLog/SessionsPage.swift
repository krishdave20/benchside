import SwiftUI

/// Every session, in one of three orders. Only the topics are made by anyone. Months and protocols
/// come from the record itself.
struct SessionsPage: View {
    enum Order: String, CaseIterable { case recent, topics, protocols }

    @State private var order = Order.recent
    @State private var editing: TopicDraft?
    @Environment(SessionLog.self) private var log
    @Environment(TopicBook.self) private var topics
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    private let text = SessionText()

    var body: some View {
        List {
            LogNotice().onPage()
            if log.all.isEmpty {
                EmptyPage(title: "notebook.empty.title", labware: .plate) {
                    Button(Copy.text("home.start")) { log.start() }.buttonStyle(InkButtonStyle(isProminent: true))
                }
                if !log.notes.isEmpty { notes }
            } else {
                if !log.past.isEmpty {
                    Picker(Copy.text("notebook.order"), selection: $order) {
                        ForEach(Order.allCases, id: \.self) { Text(Copy.text("notebook.order.\($0.rawValue)")).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .onPage()
                }
                // With no past session there is no switch, so the page must not depend on it.
                switch log.past.isEmpty ? .recent : order {
                case .recent: recent
                case .topics: byTopic
                case .protocols: byProtocol
                }
            }
        }
        .notebookList()
        .sheet(item: $editing) { TopicEditor(draft: $0) }
    }

    // MARK: Recent

    @ViewBuilder private var recent: some View {
        notes
        if let session = log.current {
            SheetTitle("notebook.now")
            SessionRow(session: session).onSheet()
        }
        ForEach(months, id: \.name) { month in
            SheetTitle(words: month.name)
            SessionRows(sessions: month.sessions)
        }
    }

    private var notes: some View {
        NavigationLink(value: NotebookPage.notes) {
            NotebookLine(name: Copy.text("home.notes"), symbol: "pencil").badge(log.notes.count)
        }
        .onSheet()
    }

    /// Newest first, like the sessions in them.
    private var months: [(name: String, sessions: [Session])] {
        log.past.reduce(into: []) { months, session in
            let name = session.startedAt.formatted(.dateTime.month(.wide).year())
            if months.last?.name == name { months[months.count - 1].sessions.append(session) } else { months.append((name, [session])) }
        }
    }

    // MARK: Topics

    @ViewBuilder private var byTopic: some View {
        let outline = topics.list.outline
        let loose = topics.loose.count
        let notes = topics.noteCounts
        if outline.isEmpty {
            Text(Copy.text("topic.empty")).foregroundStyle(Look.faintInk).onPage()
        }
        ForEach(Array(outline.enumerated()), id: \.element.id) { index, topic in
            let contents = text.contents(topics.sessions(in: topic.id).count, notes: notes[topic.id] ?? 0)
            NavigationLink(value: NotebookPage.topic(topic.id)) {
                NotebookLine(name: topic.name, symbol: "bookmark.fill", detail: contents)
                    .padding(.leading, topics.list.parent(of: topic.id) == nil ? 0 : 28)
            }
            .accessibilityLabel("\(topics.list.label(topic.id) ?? topic.name), \(contents)")
            .onSheet(row: index, of: outline.count)
        }
        if loose > 0 || notes[nil] != nil {
            NavigationLink(value: NotebookPage.loose) {
                NotebookLine(name: Copy.text("topic.loose"), symbol: "doc", detail: text.contents(loose, notes: notes[nil] ?? 0))
            }
                .padding(.top, outline.isEmpty ? 0 : 6)
                .onSheet()
        }
        Button { editing = TopicDraft() } label: {
            Label(Copy.text("topic.new"), systemImage: "plus").frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle())
        .onPage()
    }

    // MARK: Protocols

    @ViewBuilder private var byProtocol: some View {
        let shelves = ProtocolShelf.all(from: log.all)
        if shelves.isEmpty { Text(Copy.text("notebook.noProtocols")).foregroundStyle(Look.faintInk).onPage() }
        ForEach(Array(shelves.enumerated()), id: \.element.id) { index, shelf in
            NavigationLink(value: NotebookPage.ran(shelf.id)) {
                NotebookLine(
                    name: shelf.title(in: library), symbol: "list.clipboard", detail: text.contents(shelf.sessions.count, notes: 0))
            }
            .onSheet(row: index, of: shelves.count)
        }
    }
}

extension ProtocolShelf {
    /// What the protocol is called now. One that is no longer saved keeps the name it ran under.
    @MainActor func title(in library: ItemKeeper<SavedProtocol>) -> String {
        if case .saved(let id) = id { library[id]?.content.name ?? name } else { name }
    }
}

/// Sessions on one sheet. Each can be deleted by a swipe, after a question.
struct SessionRows: View {
    let sessions: [Session]

    var body: some View {
        ForEach(Array(sessions.enumerated()), id: \.element.id) { index, session in
            SessionRow(session: session).onSheet(row: index, of: sessions.count)
        }
    }
}

struct SessionRow: View {
    let session: Session
    @State private var toDelete: Session?
    @State private var isFiling = false
    @Environment(TopicBook.self) private var topics
    private let text = SessionText()

    var body: some View {
        NavigationLink(value: NotebookPage.session(session.id)) {
            VStack(alignment: .leading, spacing: 4) {
                Text(session.title ?? text.moment(session.startedAt)).font(.system(.headline, design: .serif))
                if session.title != nil { Text(text.moment(session.startedAt)).font(.subheadline) }
                Text(counts(spoken: false))
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(Look.faintInk)
                    .accessibilityLabel(counts(spoken: true))
                if let topic = topics.list.label(session.topic) {
                    Label(topic, systemImage: "bookmark.fill").font(.subheadline).foregroundStyle(Look.faintInk)
                }
            }
            .padding(.vertical, 4)
        }
        .swipeActions {
            // Not marked as destructive: that would take the row away before anyone has said yes.
            Button { toDelete = session } label: { Label(Copy.text("entry.delete"), systemImage: "trash") }.tint(.red)
            Button { isFiling = true } label: { Label(Copy.text("topic.file"), systemImage: "bookmark") }.tint(Look.accent)
        }
        .askToDelete($toDelete)
        .sheet(isPresented: $isFiling) { SessionTopicPicker(id: session.id) }
    }

    private func counts(spoken: Bool) -> String {
        "\(text.duration(session.duration(at: .now), spoken: spoken)), \(text.count("session.entries", session.entries.count))"
    }
}
