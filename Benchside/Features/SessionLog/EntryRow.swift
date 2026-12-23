import SwiftUI

/// One line in the record. It can be deleted by a swipe or from its menu, and a note can be changed.
struct EntryRow: View {
    let entry: LogEntry
    var showsDay = false
    /// On the page of a session. An entry from a later day shows its day.
    var sessionStart: Date?
    /// The topic a note is in, on pages where that isn't clear.
    var topic: String?
    @State private var isEditing = false
    @State private var isFiling = false
    @Environment(SessionLog.self) private var log
    @Environment(ProtocolDesk.self) private var desk: ProtocolDesk?
    private let text = SessionText()

    var body: some View {
        HStack(spacing: 8) {
            if case .calculation(let made) = entry.content {
                NavigationLink(value: NotebookPage.calculation(made)) { label }
            } else if case .step(let event) = entry.content, desk?[event.run] != nil {
                NavigationLink(value: NotebookPage.run(event.run)) { label }
            } else {
                label
            }
            menu
        }
        .swipeActions { Button(role: .destructive) { log.remove(entry.id) } label: { deleteLabel } }
        .sheet(isPresented: $isEditing) { NoteSheet(editing: entry) }
        .sheet(isPresented: $isFiling) { NoteTopicPicker(id: entry.id) }
    }

    private var menu: some View {
        Menu {
            if entry.isNote {
                Button { isEditing = true } label: { Label(Copy.text("note.edit"), systemImage: "pencil") }
                PinButton(.note(entry.id))
            }
            // Every note, and a calculation kept outside a session. The rest belongs to its session.
            if entry.isNote || log.session(with: entry.id) == nil {
                Button { isFiling = true } label: { Label(Copy.text("topic.file"), systemImage: "bookmark") }
            }
            AskPIButton(entry: entry)
            Button(role: .destructive) { log.remove(entry.id) } label: { deleteLabel }
        } label: {
            Image(systemName: "ellipsis")
                .foregroundStyle(Look.faintInk)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        // In a list, a plain button would also react to a tap anywhere in the row.
        .buttonStyle(.borderless)
        .accessibilityLabel(Copy.text("entry.more.about", text.title(entry.content)))
    }

    private var deleteLabel: some View { Label(Copy.text("entry.delete"), systemImage: "trash") }

    private var label: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: text.symbol(entry.content)).foregroundStyle(Look.accent).iconColumn(24)
            VStack(alignment: .leading, spacing: 3) {
                Text(text.title(entry.content)).font(.body.weight(entry.isNote ? .regular : .semibold))
                if let detail = text.detail(entry.content) {
                    // On a note it is only the tag. On anything else it is the numbers.
                    Text(detail).font(entry.isNote ? .subheadline : .body).foregroundStyle(entry.isNote ? Look.faintInk : Look.ink)
                }
                Text(time).font(.footnote).foregroundStyle(Look.faintInk)
                if let topic { Label(topic, systemImage: "bookmark.fill").labelStyle(.tight).font(.footnote).foregroundStyle(Look.faintInk) }
            }
            .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            [text.title(entry.content), text.detail(entry.content, spoken: true), time, topic].compactMap(\.self).joined(separator: ". "))
    }

    private var time: String {
        let time = showsDay ? text.moment(entry.at) : text.moment(entry.at, now: sessionStart ?? entry.at)
        return entry.earlier.isEmpty ? time : Copy.text("entry.changed", time)
    }
}
