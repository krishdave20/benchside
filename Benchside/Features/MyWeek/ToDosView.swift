import SwiftUI

/// Things to do, from a meeting or written here.
struct ToDosView: View {
    @State private var writing: WordsRequest?
    @State private var editing: LogEntry?
    @State private var offer: UndoOffer?
    @Environment(MyWeek.self) private var week
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let open = week.openToDos
        let done = week.doneToDos
        List {
            WeekNotice()
            if open.isEmpty { WeekEmpty(name: "toDos", labware: .timer) }
            rows(open)
            Button { writing = WordsRequest(title: Copy.text("week.toDo"), list: list) { week.addToDo($0) } } label: {
                Label(Copy.text("week.toDo.add"), systemImage: "plus").frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
            .onPage()
            if !done.isEmpty {
                WeekTitle(Copy.text("week.toDos.done"))
                rows(done)
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: open.map(\.id))
        .inkList()
        .undoBar()
        .offersUndo($offer)
        .navigationTitle(Copy.text("week.toDos"))
        .asksForWords($writing)
        .sheet(item: $editing) { NoteSheet(editing: $0) }
    }

    private var list: PasteJob {
        .words({ week.openToDos.compactMap { $0.note?.text } }) { lines in
            for line in lines { week.addToDo(line) }
            return nil
        }
    }

    private func rows(_ entries: [LogEntry]) -> some View {
        ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
            let words = entry.note?.text ?? ""
            HStack(spacing: 8) {
                TickButton(isDone: week.mark(entry.id).isDone, label: words) { offer = week.tick(entry) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(words)
                    if let origin = week.mark(entry.id).origin, let question = week.question(origin.id) {
                        Text(Copy.text("week.toDo.from", question.words)).font(.footnote).foregroundStyle(Look.faintInk)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                MoreMenu(about: words) {
                    Button { editing = entry } label: { Label(Copy.text("note.edit"), systemImage: "pencil") }
                    Button(role: .destructive) { week.log.remove(entry.id) } label: {
                        Label(Copy.text("entry.delete"), systemImage: "trash")
                    }
                }
            }
            .swipeActions {
                Button(role: .destructive) { week.log.remove(entry.id) } label: {
                    Label(Copy.text("entry.delete"), systemImage: "trash")
                }
            }
            .onSheet(row: index, of: entries.count)
        }
    }
}
