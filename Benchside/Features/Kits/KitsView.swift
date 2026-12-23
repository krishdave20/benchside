import SwiftUI

/// The kits somebody has open, each with what was done to it. Reached from My stocks.
struct KitsView: View {
    @Environment(LocationBook.self) private var book
    @Environment(LabThings.self) private var lab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editing: KitDraft?
    @State private var offer: UndoOffer?

    var body: some View {
        List {
            if let notice = lab.kits.notice { KitNotice(notice: notice) }
            ListNote(words: Copy.text("kit.body"), labware: .tube, isEmpty: lab.kits.items.isEmpty).onPage()
            let kits = lab.kits.items.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            ForEach(Array(kits.enumerated()), id: \.element.id) { index, kit in
                Button { editing = KitDraft(kit) } label: { KitRow(kit: kit) }
                    .buttonStyle(.plain)
                    .accessibilityHint(Copy.text("kit.edit.hint"))
                    .swipeActions {
                        Button(role: .destructive) { offer = lab.delete(kit, book: book) } label: {
                            Label(Copy.text("kit.delete"), systemImage: "trash")
                        }
                    }
                    .onSheet(row: index, of: kits.count, hasIcon: false)
            }
            Button { editing = KitDraft() } label: {
                Label(Copy.text("kit.add"), systemImage: "plus").frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
            .onPage()
        }
        .inkList()
        .navigationTitle(Copy.text("kit.title"))
        .animation(reduceMotion ? nil : .snappy, value: lab.kits.items)
        .offersUndo($offer)
        .sheet(item: $editing) { draft in KitEditor(draft: draft, deleted: { offer = $0 }) }
    }
}

extension LabThings {
    /// Deletes a kit, and says how to get it back.
    func delete(_ kit: ReagentKit, book: LocationBook) -> UndoOffer {
        kits.remove(kit.id)
        return UndoOffer(words: Copy.text("pipette.deleted", kit.name)) { [self] in book.putBack(kit, in: kits) }
    }
}

struct KitRow: View {
    let kit: ReagentKit
    @Environment(LocationBook.self) private var book

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(kit.name).font(Look.title(.headline))
            if let place = book.list.label(kit.place) {
                Label(place, systemImage: "mappin.and.ellipse").labelStyle(.tight).font(.subheadline)
            }
            NearExpiry(day: kit.expires)
            ForEach(kit.setup) { setup in
                VStack(alignment: .leading, spacing: 0) {
                    Text(setup.text)
                    Text(StockText().day(setup.day)).font(.subheadline).monospacedDigit().foregroundStyle(Look.faintInk)
                }
            }
            if let contents = kit.contents { Text(contents.joined(separator: ", ")).font(.subheadline).lineLimit(3) }
            if let note = kit.note { Text(note).font(.subheadline).foregroundStyle(Look.faintInk).lineLimit(3) }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(KitText(places: book.list).label(kit, spoken: true))
    }
}

/// The form for one kit: its name, and a line with a day for each thing done to it.
struct KitEditor: View {
    @State var draft: KitDraft
    var deleted: (UndoOffer) -> Void = { _ in }

    private enum Entry { case name, line, contents, note }

    @Environment(LabThings.self) private var lab
    @Environment(LocationBook.self) private var book
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Entry?
    @State private var problem: KitDraft.Problem?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    field("kit.name", .name, $draft.name, hint: "kit.name.example").sketchCard()
                    setup.sketchCard()
                    VStack(alignment: .leading, spacing: 18) {
                        field("kit.contents", .contents, $draft.contents, hint: "kit.contents.example", axis: .vertical)
                        field("kit.note.title", .note, $draft.note, hint: "", axis: .vertical)
                    }
                    .sketchCard()
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Copy.text("place.location")).font(.headline).accessibilityHidden(true)
                        PlaceField(selection: draft.place, thing: draft.id, isOnTape: false) { draft.place = $0 }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .sketchCard()
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Copy.text("expiry.title")).font(.headline).accessibilityHidden(true)
                        DayField(day: $draft.expires, key: "expiry.title", isOnTape: false)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .sketchCard()
                    if let problem {
                        Label(Copy.text("kit.problem.\(problem.rawValue)"), systemImage: "exclamationmark.triangle.fill")
                            .font(.headline)
                            .symbolRenderingMode(.multicolor)
                            .sketchCard()
                    }
                    Button(action: save) { Text(Copy.text("kit.save")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                    if draft.isNew, draft.name.isBlank {
                        PasteLink(job: .kits(lab, book: book)) { offer in
                            if let offer { deleted(offer) }
                            dismiss()
                        }
                    }
                    if let saved = lab.kits[draft.id] {
                        Button {
                            deleted(lab.delete(saved, book: book))
                            dismiss()
                        } label: {
                            Label(Copy.text("kit.delete"), systemImage: "trash").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(InkButtonStyle())
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text(draft.isNew ? "kit.new" : "kit.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("pipette.cancel")) { dismiss() } }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(Copy.text("calc.done")) { focus = nil }.fontWeight(.bold)
                }
            }
        }
        .tint(Look.accent)
        .onChange(of: draft) { problem = nil }
        .buzzes(.warning, trigger: problem) { _, new in new != nil }
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(Copy.text("kit.setup")).font(.headline).accessibilityAddTraits(.isHeader)
            ForEach($draft.setup) { $line in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        TextField("", text: $line.text, axis: .vertical).accessibilityLabel(Copy.text("kit.line"))
                        date($line.day)
                    }
                    Spacer(minLength: 8)
                    Button { draft.setup.removeAll { $0.id == line.id } } label: {
                        Image(systemName: "xmark").font(.subheadline.bold()).frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Copy.text("kit.line.remove", line.text))
                }
            }
            field("kit.line", .line, $draft.line, hint: "kit.line.example", showsTitle: false)
                .submitLabel(.done)
                .onSubmit { draft.addLine() }
            date($draft.day)
            Button { draft.addLine() } label: {
                Label(Copy.text("kit.line.add"), systemImage: "plus").frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle())
            .disabled(draft.line.isBlank)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func date(_ day: Binding<CalendarDay>) -> some View {
        DatePicker(
            Copy.text("kit.day"), selection: Binding(get: { day.wrappedValue.date() }, set: { day.wrappedValue = CalendarDay($0) }),
            displayedComponents: .date)
    }

    private func field(
        _ key: String, _ entry: Entry, _ typed: Binding<String>, hint: String, axis: Axis = .horizontal, showsTitle: Bool = true
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // Not under a heading that says the same.
            if showsTitle { Text(Copy.text(key)).font(.headline).accessibilityHidden(true) }
            TextField("", text: typed, prompt: Text(hint.isEmpty ? "" : Copy.text(hint)).foregroundStyle(Look.faintInk), axis: axis)
                .focused($focus, equals: entry)
                .inkField(isFocused: focus == entry)
                .accessibilityLabel(Copy.text(key))
        }
    }

    private func save() {
        do {
            let kit = try draft.kit()
            let before = lab.kits[kit.id]?.place
            // The picker has asked about a spot that was in use.
            book.makeRoom(at: kit.place, for: kit.id, from: before)
            lab.kits.put(kit)
            if kit.place != before { book.use(kit.location) }
            dismiss()
        } catch {
            problem = error as? KitDraft.Problem
            if let problem { AccessibilityNotification.Announcement(Copy.text("kit.problem.\(problem.rawValue)")).post() }
        }
    }
}
