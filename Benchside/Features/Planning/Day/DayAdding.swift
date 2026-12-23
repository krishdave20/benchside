import SwiftUI

/// The one way in: a field and a button. A pasted list works the same as typing.
struct DayAddField: View {
    let add: (DayEntryReader.Reading) -> Void
    @Environment(DayBook.self) private var book
    @State private var words = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .bottom, spacing: 10) {
                TextField("", text: $words, prompt: Text(Copy.text("day.add.prompt")).foregroundStyle(Look.faintInk), axis: .vertical)
                    .lineLimit(1...8)
                    .focused($isFocused)
                    .padding(.vertical, 12)
                    .inkField(isFocused: isFocused)
                    .accessibilityLabel(Copy.text("day.add.prompt"))
                    .accessibilityHint(Copy.text("day.add.hint"))
                Button(Copy.text("day.add")) {
                    let reading = book.read(words)
                    guard !reading.entries.isEmpty || !reading.leftOut.isEmpty else { return }
                    add(reading)
                    words = ""
                    isFocused = false
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
                .disabled(words.isBlank)
            }
            if isFocused { Text(Copy.text("day.add.hint")).font(.footnote).foregroundStyle(Look.faintInk) }
        }
    }
}

/// What the app made of each line. A tap changes it.
struct DayAddedCard: View {
    let look: DayBook.Look
    @Binding var added: [DayBook.Added]
    @Binding var leftOut: [String]
    @Binding var sheet: DaySheet?
    @Environment(DayBook.self) private var book

    var body: some View {
        let text = DayLineText(look)
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(Copy.text("day.added.title")).font(Look.title(.headline)).accessibilityAddTraits(.isHeader)
                Spacer()
                Button(Copy.text("day.added.ok")) { (added, leftOut) = ([], []) }
                    .buttonStyle(.borderless).font(.headline).foregroundStyle(Look.accent).frame(minWidth: 44, minHeight: 44)
            }
            ForEach(added) { item in
                VStack(alignment: .leading, spacing: 6) {
                    Button { sheet = .edit(item.id) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(book.name(item.id) ?? item.entry.words).font(.headline)
                            HStack(spacing: 6) {
                                Text(text.understood(item, plan: book.plan))
                                Image(systemName: "pencil").foregroundStyle(Look.accent).accessibilityHidden(true)
                            }
                            .font(.subheadline).foregroundStyle(Look.faintInk)
                        }
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    ForEach(text.doubts(item.entry), id: \.self) { ProblemLabel(text: $0) }
                    if case .unsure(let ids) = item.entry.what, book.plan.tasks?.contains(where: { $0.id == item.id }) == true {
                        which(item, ids)
                    }
                }
            }
            if !leftOut.isEmpty {
                Text(Copy.text("day.added.leftOut", leftOut.joined(separator: "; "))).font(.subheadline).foregroundStyle(Look.faintInk)
            }
        }
        .sketchCard()
    }

    private func which(_ item: DayBook.Added, _ ids: [UUID]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Copy.text("day.added.which"))
            ForEach(book.choices.filter { ids.contains($0.id) }) { choice in
                Button {
                    book.makeProtocol(item.id, choice.id)
                    replace(item, with: choice.id, .saved(choice.id))
                } label: { Text(choice.content.name).frame(maxWidth: .infinity) }
                    .buttonStyle(InkButtonStyle())
            }
            Button { replace(item, with: item.id, .task) } label: { Text(Copy.text("day.added.justTask")).frame(maxWidth: .infinity) }
                .buttonStyle(InkButtonStyle())
        }
    }

    private func replace(_ item: DayBook.Added, with id: UUID, _ what: DayEntry.What) {
        guard let index = added.firstIndex(of: item) else { return }
        var entry = item.entry
        entry.what = what
        added[index] = .init(id: id, entry: entry)
    }
}

/// Protocols that are likely today, to add with one tap, and all of them behind one more.
struct DayOffers: View {
    let look: DayBook.Look
    @Binding var offer: UndoOffer?
    @Binding var sheet: DaySheet?
    @Environment(DayBook.self) private var book

    var body: some View {
        // Once there is a protocol to do, the field is enough.
        if !book.choices.isEmpty, !look.day.rows.contains(where: { $0.state != .done }) {
            let likely = book.likely
            VStack(alignment: .leading, spacing: 8) {
                if !likely.isEmpty { Text(Copy.text("day.likely")).font(.subheadline).foregroundStyle(Look.faintInk) }
                ForEach(likely) { item in
                    Button {
                        let name = item.content.name
                        offer = UndoOffer(words: Copy.text("day.added.one", name), undo: book.replan { $0.toggle(item.id) })
                    } label: { row(item.content.name, "plus") }
                }
                Button { sheet = .pick } label: { row(Copy.text("day.pick"), "checklist") }
            }
            .buttonStyle(.borderless)
            .onPage()
        }
    }

    private func row(_ words: String, _ symbol: String) -> some View {
        Label(words, systemImage: symbol).font(.headline).foregroundStyle(Look.accent).multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
    }
}
