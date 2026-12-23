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
            line(Copy.text("home.notes"), symbol: "pencil").badge(log.notes.count)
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
        if outline.isEmpty {
            Text(Copy.text("topic.empty")).foregroundStyle(Look.faintInk).onPage()
        }
        ForEach(Array(outline.enumerated()), id: \.element.id) { index, topic in
            NavigationLink(value: NotebookPage.topic(topic.id)) {
                line(topic.name, symbol: "bookmark.fill", count: topics.sessions(in: topic.id).count)
                    .padding(.leading, topics.list.parent(of: topic.id) == nil ? 0 : 28)
            }
            .accessibilityLabel(
                "\(topics.list.label(topic.id) ?? topic.name), \(sessions(topics.sessions(in: topic.id).count))")
            .onSheet(row: index, of: outline.count)
        }
        if loose > 0 {
            NavigationLink(value: NotebookPage.loose) { line(Copy.text("topic.loose"), symbol: "doc", count: loose) }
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
                line(shelf.title(in: library), symbol: "list.clipboard", count: shelf.sessions.count)
            }
            .onSheet(row: index, of: shelves.count)
        }
    }

    private func sessions(_ count: Int) -> String { text.count("topic.sessions", count) }

    private func line(_ name: String, symbol: String, count: Int? = nil) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.system(.title3, design: .rounded, weight: .semibold))
                if let count { Text(sessions(count)).font(.subheadline).foregroundStyle(Look.faintInk) }
            }
        } icon: {
            Image(systemName: symbol).foregroundStyle(Look.accent)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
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
        .sheet(isPresented: $isFiling) { TopicPicker(session: session.id) }
    }

    private func counts(spoken: Bool) -> String {
        "\(text.duration(session.duration(at: .now), spoken: spoken)), \(text.count("session.entries", session.entries.count))"
    }
}
