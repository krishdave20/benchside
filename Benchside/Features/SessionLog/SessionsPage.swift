import SwiftUI

/// The Sessions divider: every session, in one of three orders. Only the topics are made by anyone. Months and protocols
/// come from the record itself.
struct SessionsPage: View {
    enum Order: String, CaseIterable { case recent, topics, protocols }

    @AppStorage("sessionsOrder") private var order = Order.recent
    @State private var editing: TopicDraft?
    @Environment(SessionLog.self) private var log
    @Environment(TopicBook.self) private var topics
    @Environment(ItemKeeper<SavedProtocol>.self) private var library
    @Environment(ProtocolDesk.self) private var desk
    @State private var offer: UndoOffer?
    private let text = SessionText()

    var body: some View {
        let runs = desk.outside(log)
        let hasPast = !log.past.isEmpty || !runs.isEmpty
        List {
            LogNotice().onPage()
            // Only after a few days away.
            CatchUpCard().onPage()
            if log.all.isEmpty, runs.isEmpty {
                EmptyPage(title: "notebook.empty.title", labware: .plate) {
                    Button(Copy.text("home.start")) { log.start() }.buttonStyle(InkButtonStyle(isProminent: true))
                }
            } else {
                if hasPast {
                    QuietMenu("notebook.order", value: $order, choices: Order.allCases) {
                        Copy.text("notebook.order.\($0.rawValue)")
                    }
                    .onPage(.first)
                }
                // With nothing in the past there is no switch, so the page must not depend on it.
                switch hasPast ? order : .recent {
                case .recent: recent(runs, hasPast: hasPast)
                case .topics: byTopic(runs)
                case .protocols: byProtocol(runs)
                }
            }
        }
        .inkList(drawsPaper: false)
        .offersUndo($offer)
        .sheet(item: $editing) { TopicEditor(draft: $0) }
    }

    // MARK: Recent

    @ViewBuilder private func recent(_ runs: [FollowedRun], hasPast: Bool) -> some View {
        if let session = log.current {
            SheetTitle("notebook.now", isFirst: !hasPast)
            SessionRow(session: session).onSheet()
        }
        ForEach(months(runs), id: \.name) { month in
            SheetTitle(words: month.name)
            RecordRows(pages: month.pages, offer: $offer)
        }
    }

    /// Newest first, like the pages in them.
    private func months(_ runs: [FollowedRun]) -> [(name: String, pages: [RecordPage])] {
        RecordPage.all(log.past, runs).reduce(into: []) { months, page in
            let name = page.startedAt.formatted(.dateTime.month(.wide).year())
            if months.last?.name == name { months[months.count - 1].pages.append(page) } else { months.append((name, [page])) }
        }
    }

    // MARK: Topics

    @ViewBuilder private func byTopic(_ runs: [FollowedRun]) -> some View {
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
        if loose > 0 || !runs.isEmpty || notes[nil] != nil {
            NavigationLink(value: NotebookPage.loose) {
                NotebookLine(name: Copy.text("topic.loose"), symbol: "doc", detail: text.contents(loose, runs: runs.count, notes: notes[nil] ?? 0))
            }
            .onSheet()
        }
        Button { editing = TopicDraft() } label: {
            Label(Copy.text("topic.new"), systemImage: "plus").frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle())
        .onPage()
    }

    // MARK: Protocols

    @ViewBuilder private func byProtocol(_ runs: [FollowedRun]) -> some View {
        let shelves = ProtocolShelf.all(from: log.all, runs: runs)
        if shelves.isEmpty { Text(Copy.text("notebook.noProtocols")).foregroundStyle(Look.faintInk).onPage() }
        ForEach(Array(shelves.enumerated()), id: \.element.id) { index, shelf in
            let sessions = shelf.sessions.count
            NavigationLink(value: NotebookPage.ran(shelf.id)) {
                NotebookLine(
                    name: shelf.title(in: library), symbol: "list.clipboard", detail: text.contents(sessions, runs: shelf.pages.count - sessions, notes: 0))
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
            SessionRow(session: session).onSheet(row: index, of: sessions.count, hasIcon: false)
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
        let name = session.title ?? text.done(in: session)
        NavigationLink(value: NotebookPage.session(session.id)) {
            VStack(alignment: .leading, spacing: 4) {
                Text(name ?? text.moment(session.startedAt)).font(.system(.headline, design: .serif)).lineLimit(3)
                if name != nil { Text(text.moment(session.startedAt)).font(.subheadline) }
                Text(counts(spoken: false))
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(Look.faintInk)
                    .accessibilityLabel(counts(spoken: true))
                if let topic = topics.list.label(session.topic) {
                    Label(topic, systemImage: "bookmark.fill").labelStyle(.tight).font(.subheadline).foregroundStyle(Look.faintInk)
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
