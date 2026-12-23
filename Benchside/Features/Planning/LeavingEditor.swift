import SwiftUI

/// Where the Before you leave list is written, reordered and cleared.
struct LeavingEditor: View {
    @Environment(LeavingBook.self) private var book
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var writing: WordsRequest?
    @State private var offer: UndoOffer?

    var body: some View {
        let items = book.list.items
        NavigationStack {
            List {
                ListNote(words: Copy.text(items.isEmpty ? "leave.empty" : "leave.hint"), labware: .clipboard, isEmpty: items.isEmpty).onPage()
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    row(item).onSheet(row: index, of: items.count, hasIcon: false)
                }
                Button { write() } label: {
                    Label(Copy.text("leave.add"), systemImage: "plus").frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
                .onPage()
            }
            .animation(reduceMotion ? nil : .snappy, value: items)
            .inkList()
            .offersUndo($offer)
            .navigationTitle(Copy.text("leave.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(Copy.text("protocol.done")) { dismiss() } } }
            .asksForWords($writing)
        }
        .tint(Look.accent)
    }

    private func write() {
        let list = PasteJob.words({ book.list.items.map(\.words) }) { lines in
            let new = lines.compactMap { line in book.change { $0.add(line) } }
            return { for id in new { book.change { $0.remove(id) } } }
        }
        writing = WordsRequest(title: Copy.text("leave.add"), list: list, pasted: { offer = $0 }) { words in book.change { $0.add(words) } }
    }

    private func row(_ item: LeavingList.Item) -> some View {
        HStack(spacing: 8) {
            Text(item.words).frame(maxWidth: .infinity, alignment: .leading)
            MoreMenu(about: item.words) {
                Button {
                    writing = WordsRequest(title: Copy.text("leave.edit"), words: item.words) { words in
                        book.change { $0.reword(item.id, words) }
                    }
                } label: { Label(Copy.text("leave.edit"), systemImage: "pencil") }
                if item != book.list.items.first {
                    Button { book.change { $0.shift(item.id, by: -1) } } label: { Label(Copy.text("leave.up"), systemImage: "arrow.up") }
                }
                if item != book.list.items.last {
                    Button { book.change { $0.shift(item.id, by: 1) } } label: { Label(Copy.text("leave.down"), systemImage: "arrow.down") }
                }
                delete(item)
            }
        }
        .swipeActions { delete(item) }
    }

    private func delete(_ item: LeavingList.Item) -> some View {
        Button(role: .destructive) {
            guard let removed = book.change({ $0.remove(item.id) }) else { return }
            offer = UndoOffer(words: Copy.text("leave.deleted", item.words)) {
                book.change { $0.restore(removed.item, at: removed.index) }
            }
        } label: { Label(Copy.text("leave.delete"), systemImage: "trash") }
    }
}
