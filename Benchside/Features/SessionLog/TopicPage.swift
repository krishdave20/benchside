import SwiftUI

/// One topic: the smaller topics in it, its sessions and its notes. A note from one of the sessions
/// is listed once, with the other notes.
struct TopicPage: View {
    let id: Topic.ID
    @State private var editing: TopicDraft?
    @State private var isMerging = false
    @Environment(TopicBook.self) private var topics
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let inner = topics.list.topics(in: id)
        let sessions = topics.sessions(in: id)
        let notes = topics.notes(in: id)
        let counts = topics.noteCounts
        List {
            if let parent = topics.list.parent(of: id) {
                Label(parent.name, systemImage: "bookmark").font(.headline).foregroundStyle(Look.faintInk)
                    .accessibilityLabel(Copy.text("topic.in", parent.name))
                    .onPage()
            }
            ForEach(Array(inner.enumerated()), id: \.element.id) { index, topic in
                NavigationLink(value: NotebookPage.topic(topic.id)) {
                    NotebookLine(
                        name: topic.name, symbol: "bookmark.fill",
                        detail: SessionText().contents(topics.sessions(in: topic.id).count, notes: counts[topic.id] ?? 0))
                }
                .onSheet(row: index, of: inner.count)
            }
            if !(inner.isEmpty && notes.isEmpty), !sessions.isEmpty { SheetTitle("topic.sessions") }
            SessionRows(sessions: sessions)
            if !notes.isEmpty { SheetTitle("home.notes") }
            NoteRows(notes: notes)
            if inner.isEmpty, sessions.isEmpty, notes.isEmpty {
                Text(Copy.text("topic.nothing")).foregroundStyle(Look.faintInk).onPage()
            }
        }
        .notebookList()
        .navigationTitle(topics.list[id]?.name ?? "")
        .toolbar { if let topic = topics.list[id] { menu(topic) } }
        .sheet(item: $editing) { TopicEditor(draft: $0) }
        .sheet(isPresented: $isMerging) { MergePicker(id: id) { dismiss() } }
    }

    private func menu(_ topic: Topic) -> some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button(Copy.text("topic.edit"), systemImage: "pencil") { editing = TopicDraft(topic) }
                if topics.list.parent(of: id) == nil {
                    Button(Copy.text("topic.new.inside"), systemImage: "plus") { editing = TopicDraft(inside: id) }
                }
                if !topics.list.canMerge(id).isEmpty {
                    Button(Copy.text("topic.merge"), systemImage: "arrow.triangle.merge") { isMerging = true }
                }
                // No question first. Every session and note stays, and Undo brings the topic back.
                Button(Copy.text("topic.delete"), systemImage: "trash", role: .destructive) {
                    topics.remove(id)
                    dismiss()
                }
            } label: { Label(Copy.text("entry.more"), systemImage: "ellipsis.circle") }
        }
    }
}

/// Sessions and notes in no topic, and protocols followed without a session.
struct LoosePages: View {
    @State private var offer: UndoOffer?
    @Environment(TopicBook.self) private var topics
    @Environment(SessionLog.self) private var log
    @Environment(ProtocolDesk.self) private var desk

    var body: some View {
        let pages = RecordPage.all(topics.loose, desk.outside(log))
        let notes = topics.notes(in: nil)
        List {
            if !pages.isEmpty, !notes.isEmpty { SheetTitle("topic.sessions") }
            RecordRows(pages: pages, offer: $offer)
            if !notes.isEmpty { SheetTitle("home.notes") }
            NoteRows(notes: notes)
            if pages.isEmpty, notes.isEmpty {
                Text(Copy.text("topic.nothing")).foregroundStyle(Look.faintInk).onPage()
            }
        }
        .notebookList()
        .offersUndo($offer)
        .navigationTitle(Copy.text("topic.loose"))
    }
}

/// The sessions that ran one protocol, and the runs of it without a session.
struct ProtocolSessions: View {
    let id: ProtocolShelf.ID
    @State private var offer: UndoOffer?
    @Environment(ProtocolDesk.self) private var desk
    @Environment(SessionLog.self) private var log
    @Environment(ItemKeeper<SavedProtocol>.self) private var library

    var body: some View {
        let shelf = ProtocolShelf.all(from: log.all, runs: desk.outside(log)).first { $0.id == id }
        List { RecordRows(pages: shelf?.pages ?? [], offer: $offer) }
            .notebookList()
            .offersUndo($offer)
            .navigationTitle(shelf?.title(in: library) ?? "")
    }
}

/// In a session: its topic, or one quiet suggestion. Nothing at all until there is a topic to name.
struct TopicLine: View {
    let session: Session
    @State private var isPicking = false
    @State private var guess: TopicFiler.Suggestion?
    @Environment(TopicBook.self) private var topics

    var body: some View {
        content
            .sheet(isPresented: $isPicking) { SessionTopicPicker(id: session.id) }
            .task(id: Basis(session: session, topics: topics.list)) {
                guess = nil
                guess = await topics.guess(for: session)
            }
    }

    /// What a guess is made from. When any of it changes, the old one no longer counts.
    private struct Basis: Equatable {
        let session: Session
        let topics: TopicList
    }

    @ViewBuilder private var content: some View {
        if let label = topics.list.label(session.topic) {
            button(label, symbol: "bookmark.fill") { isPicking = true }.accessibilityHint(Copy.text("topic.change.hint"))
        } else if let suggestion = topics.suggestion(for: session) ?? guess, name(suggestion) != "" {
            button(Copy.text("topic.suggest", name(suggestion)), symbol: "bookmark") { topics.accept(suggestion, for: session.id) }
        } else if session.isEnded, !session.isTopicChosen, !topics.list.all.isEmpty {
            button(Copy.text("topic.pick"), symbol: "bookmark") { isPicking = true }
        }
    }

    private func name(_ suggestion: TopicFiler.Suggestion) -> String {
        switch suggestion {
        case .topic(let id): topics.list.label(id) ?? ""
        case .new(_, let name): name
        }
    }

    private func button(_ words: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(words, systemImage: symbol).font(.headline).multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        // In a list, a plain button would also react to a tap anywhere in the row.
        .buttonStyle(.borderless)
        .foregroundStyle(Look.accent)
    }
}
