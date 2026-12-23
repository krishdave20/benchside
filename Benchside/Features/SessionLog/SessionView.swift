import SwiftUI

/// One session from start to end.
struct SessionView: View {
    let id: Session.ID
    @State private var toDelete: Session?
    @State private var isNaming = false
    @State private var isFiling = false
    @State private var isWriting = false
    @State private var isSharing = false
    @State private var name = ""
    @State private var again: RunLink?
    @Environment(SessionLog.self) private var log
    @Environment(TopicBook.self) private var topics
    @Environment(ProtocolDesk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let text = SessionText()

    var body: some View {
        List {
            if let session = log[id] {
                SessionCounts(session: session).onSheet()
                if hasTopicLine(session) { TopicLine(session: session).onSheet() }
                if session.isEnded {
                    NavigationLink { MethodsView(id: id) } label: {
                        WeekRow(title: Copy.text("week.methods"), symbol: "doc.text")
                    }
                    .onSheet(row: 0, of: 2)
                    Button { isSharing = true } label: {
                        WeekRow(title: Copy.text("paper.open"), symbol: "doc.richtext")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                        .buttonStyle(.plain)
                        .onSheet(row: 1, of: 2)
                }
                if session.isEnded, Extras.shared.isOn(.stamp) { VictoryStamp(session: id).onPage() }
                AgainRows(runs: desk.finished(in: session)) { again = RunLink(id: $0) }
                CompareRows(runs: desk.finished(in: session).filter { !desk.comparable(to: $0).isEmpty })
                SheetTitle("session.timeline")
                if session.entries.isEmpty {
                    Text(Copy.text("session.nothing")).foregroundStyle(Look.faintInk).onPage()
                }
                ForEach(Array(session.entries.enumerated()), id: \.element.id) { index, entry in
                    EntryRow(entry: entry, sessionStart: session.startedAt).onSheet(row: index, of: session.entries.count)
                }
                Button { isWriting = true } label: {
                    Label(Copy.text("session.addNote"), systemImage: "square.and.pencil").frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle())
                .onPage()
                BottlesUsed(session: session)
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: log[id]?.entries.count)
        .notebookList()
        .navigationTitle(log[id].map { $0.title ?? text.moment($0.startedAt) } ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { if let session = log[id] { menu(session) } }
        .askToDelete($toDelete) { dismiss() }
        .sheet(isPresented: $isFiling) { SessionTopicPicker(id: id) }
        .sheet(isPresented: $isWriting) { NoteSheet(into: id) }
        .sheet(isPresented: $isSharing) { SessionPaperView(id: id) }
        .startsAgain($again)
        .alert(Copy.text("session.name"), isPresented: $isNaming) {
            TextField(Copy.text("session.name.hint"), text: $name)
            Button(Copy.text("note.save")) { log.renameSession(id, to: name) }
            Button(Copy.text("entry.cancel"), role: .cancel) {}
        }
    }

    /// An empty row would still draw its sheet.
    private func hasTopicLine(_ session: Session) -> Bool {
        topics.list[session.topic] != nil || topics.suggestion(for: session) != nil
            || (session.isEnded && !session.isTopicChosen && !topics.list.all.isEmpty)
    }

    private func menu(_ session: Session) -> some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button {
                    name = session.title ?? ""
                    isNaming = true
                } label: { Label(Copy.text("session.name"), systemImage: "character.cursor.ibeam") }
                Button { isFiling = true } label: { Label(Copy.text("topic.file"), systemImage: "bookmark") }
                Button(role: .destructive) { toDelete = session } label: {
                    Label(Copy.text("session.delete"), systemImage: "trash")
                }
            } label: { Label(Copy.text("entry.more"), systemImage: "ellipsis.circle") }
        }
    }
}
