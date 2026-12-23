import SwiftUI

/// One line in the record. It can be deleted by a swipe or from its menu, and a note can be changed.
struct EntryRow: View {
    let entry: LogEntry
    var showsDay = false
    @State private var isEditing = false
    @Environment(SessionLog.self) private var log
    private let text = SessionText()

    var body: some View {
        HStack(spacing: 8) {
            if case .calculation(let made) = entry.content {
                NavigationLink(value: NotebookPage.calculation(made)) { label }
            } else {
                label
            }
            menu
        }
        .swipeActions { Button(role: .destructive) { log.remove(entry.id) } label: { deleteLabel } }
        .sheet(isPresented: $isEditing) { NoteSheet(editing: entry) }
    }

    private var menu: some View {
        Menu {
            if entry.isNote {
                Button { isEditing = true } label: { Label(Copy.text("note.edit"), systemImage: "pencil") }
                PinButton(.note(entry.id))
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
            Image(systemName: text.symbol(entry.content)).foregroundStyle(Look.accent).frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(text.title(entry.content)).font(.body.weight(entry.isNote ? .regular : .semibold))
                if let detail = text.detail(entry.content) { Text(detail) }
                Text(time).font(.footnote).foregroundStyle(Look.faintInk)
            }
            .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            [text.title(entry.content), text.detail(entry.content, spoken: true), time].compactMap(\.self).joined(separator: ". "))
    }

    private var time: String {
        let time = showsDay ? text.moment(entry.at) : entry.at.formatted(date: .omitted, time: .shortened)
        return entry.earlier.isEmpty ? time : Copy.text("entry.changed", time)
    }
}
