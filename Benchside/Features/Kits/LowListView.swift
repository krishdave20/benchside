import SwiftUI

/// What is running low, as the person wrote it. Reached from My stocks.
struct LowListView: View {
    @Environment(LabThings.self) private var lab
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(LocationBook.self) private var book
    @Environment(ProfileKeeper.self) private var profile
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isTyping: Bool
    @State private var typed = ""
    @State private var renaming: LowItem?
    @State private var newName = ""
    @State private var newNote = ""
    @State private var offer: UndoOffer?
    @State private var bottle: StockDraft?

    var body: some View {
        List {
            if let notice = lab.low.notice { KitNotice(notice: notice) }
            VStack(alignment: .leading, spacing: 12) {
                ListNote(words: Copy.text("low.body"), labware: .bottle, isEmpty: lab.low.items.isEmpty)
                TextField("", text: $typed, prompt: Text(Copy.text("low.example")).foregroundStyle(Look.faintInk))
                    .submitLabel(.done)
                    .focused($isTyping)
                    .inkField(isFocused: isTyping)
                    .accessibilityLabel(Copy.text("low.name"))
                    .onSubmit(add)
                Button(action: add) { Label(Copy.text("low.add"), systemImage: "plus").frame(maxWidth: .infinity) }
                    .buttonStyle(InkButtonStyle(isProminent: true))
                    .disabled(typed.isBlank)
                if typed.isBlank { PasteLink(job: .low(lab)) { offer = $0 } }
            }
            .onPage()
            let items = lab.low.items
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                row(item).onSheet(row: index, of: items.count, hasIcon: false)
            }
        }
        .inkList()
        .navigationTitle(Copy.text("low.title"))
        .toolbar {
            if !lab.low.items.isEmpty {
                ToolbarItem(placement: .topBarTrailing) { ShareLink(item: lab.lowList.note) }
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: lab.low.items)
        .offersUndo($offer)
        .sheet(item: $bottle) { StockEditor(draft: $0) }
        .alert(Copy.text("low.edit"), isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } }), presenting: renaming) { item in
            TextField(Copy.text("low.name"), text: $newName)
            TextField(Copy.text("low.note"), text: $newNote)
            Button(Copy.text("low.save")) { rename(item) }
            Button(Copy.text("pipette.cancel"), role: .cancel) {}
        }
    }

    private func row(_ item: LowItem) -> some View {
        HStack(spacing: 12) {
            Button {
                (newName, newNote) = (item.name, item.note ?? "")
                renaming = item
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name).font(Look.title(.headline)).multilineTextAlignment(.leading)
                    if let old = item.bottle, let words = label(old) {
                        Text(words).font(.subheadline).monospacedDigit().multilineTextAlignment(.leading)
                            .accessibilityLabel(label(old, spoken: true) ?? words)
                    }
                    if let note = item.note { Text(note).font(.subheadline).multilineTextAlignment(.leading) }
                    Text(StockText().day(item.day)).font(.subheadline).monospacedDigit().foregroundStyle(Look.faintInk)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Copy.text("low.edit"))
            Button { got(item) } label: {
                Image(systemName: "checkmark").font(.headline).frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Copy.text("low.got", item.name))
        }
        .swipeActions {
            Button(role: .destructive) { offer = lab.delete(item) } label: {
                Label(Copy.text("low.remove"), systemImage: "trash")
            }
        }
    }

    /// "50 mg/mL, C4, Box A", as it is now, or as it was if the bottle is gone.
    private func label(_ old: Stock, spoken: Bool = false) -> String? {
        let now = shelf[old.id] ?? old
        return [StockText().strength(now, spoken: spoken), book.list.label(now.place)].compactMap(\.self).joined(separator: ", ").nilIfBlank
    }

    private func got(_ item: LowItem) {
        var done = lab.delete(item)
        if let next = lab.nextBottle(for: item, shelf: shelf, book: book, initials: profile.profile.initials) {
            done.next = .init(words: Copy.text("low.got.bottle")) { bottle = next }
        }
        offer = done
    }

    private func add() {
        lab.runningLow(typed)
        typed = ""
    }

    private func rename(_ item: LowItem) {
        guard let name = newName.nilIfBlank else { return }
        var changed = item
        changed.name = name
        changed.note = newNote.nilIfBlank
        lab.low.put(changed)
    }
}

extension LabThings {
    /// Takes one off the list, and says how to get it back.
    func delete(_ item: LowItem) -> UndoOffer {
        low.remove(item.id)
        return UndoOffer(words: Copy.text("low.removed", item.name)) { [self] in low.put(item) }
    }
}

/// On a bottle's label: puts it on the list, or takes it off again.
struct LowButton: View {
    let bottle: Stock
    @Environment(LabThings.self) private var lab

    var body: some View {
        let item = lab.lowList.item(bottle.name)
        Button {
            if let item { lab.low.remove(item.id) } else { lab.runningLow(bottle.name, from: bottle) }
        } label: {
            Label(Copy.text(item == nil ? "low.bottle.add" : "low.bottle.remove"), systemImage: item == nil ? "list.bullet" : "minus")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle())
    }
}
