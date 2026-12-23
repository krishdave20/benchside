import SwiftUI

/// The form for one bottle: a strip of tape on a flask, written on in marker. The flask fills up
/// as the label does, and looks happy once everything on it makes sense.
struct StockEditor: View {
    @State var draft: StockDraft
    /// Gets the bottle after it is saved, so a calculator can use it straight away.
    var saved: (Stock) -> Void = { _ in }
    /// Gets the way back if the bottle is deleted here, for the screen underneath to show.
    var deleted: (UndoOffer) -> Void = { _ in }

    enum Entry { case name, number, initials, note }

    @Environment(ItemKeeper<Stock>.self) private var shelf
    @Environment(LocationBook.self) private var book
    @Environment(ProfileKeeper.self) private var profile
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Entry?
    @State private var problem: StockDraft.Problem?
    @State private var isLooking = false
    private let text = StockText()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    WriteOnFlask(filled: filled, isHappy: isComplete) { fields }
                    if let problem {
                        Label(text.problem(problem), systemImage: "exclamationmark.triangle.fill")
                            .font(.headline)
                            .symbolRenderingMode(.multicolor)
                            .sketchCard()
                    }
                    Button(action: save) { Text(Copy.text("stock.save")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                    if let bottle = draft.id.flatMap({ shelf[$0] }) {
                        ThawCard(bottle: bottle)
                        LowButton(name: bottle.name)
                        SessionsUsing(bottle: bottle.id)
                        Button {
                            deleted(shelf.delete(bottle))
                            dismiss()
                        } label: {
                            Label(Copy.text("stock.delete"), systemImage: "trash").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(InkButtonStyle())
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text(draft.id == nil ? "stock.new" : "stock.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.text("stock.cancel")) { dismiss() }
                }
                if let id = draft.id {
                    ToolbarItem(placement: .primaryAction) {
                        Menu { PinButton(.bottle(id)) } label: {
                            Label(Copy.text("pin.more.bottle"), systemImage: "ellipsis.circle")
                        }
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    if let next = focus?.next { Button(Copy.text("calc.next")) { focus = next } }
                    Button(Copy.text("calc.done")) { focus = nil }.fontWeight(.bold)
                }
            }
        }
        .tint(Look.accent)
        .onChange(of: draft) { problem = nil }
        .sensoryFeedback(.warning, trigger: problem) { _, new in new != nil }
    }

    private var isComplete: Bool { (try? draft.stock(among: shelf.items)) != nil }

    /// How much is written, for the liquid in the flask.
    private var filled: Double {
        let lines = [
            draft.name.nilIfBlank != nil, draft.number.nilIfBlank != nil, draft.made != nil,
            draft.initials.nilIfBlank != nil, draft.place.location != nil, draft.note.nilIfBlank != nil,
        ]
        return Double(lines.count { $0 }) / Double(lines.count)
    }

    private func save() {
        do {
            let stock = try draft.stock(among: shelf.items)
            let before = shelf[stock.id]?.place
            // The picker has asked about a spot that was in use.
            book.makeRoom(at: stock.place, for: stock.id, from: before)
            shelf.put(stock)
            if stock.place != before { book.use(stock.location) }
            profile.remember(initials: stock.initials)
            saved(stock)
            dismiss()
        } catch {
            problem = error as? StockDraft.Problem
            if let problem { AccessibilityNotification.Announcement(text.problem(problem)).post() }
        }
    }

    // MARK: Fields

    private var fields: some View {
        VStack(alignment: .leading, spacing: 12) {
            line("stock.name", .name, text: $draft.name, size: 32, hint: "stock.name.example")
                .submitLabel(.next)
                .onSubmit { focus = .number }
            TapeLine(title: Copy.text("stock.concentration"), isWriting: focus == .number, letters: draft.number.count) {
                HStack(spacing: 10) {
                    entry("stock.concentration", .number, text: $draft.number, size: 28, hint: "stock.concentration.example")
                        .keyboardType(.decimalPad)
                    unit
                }
            }
            // Side by side when they fit, one above the other in large type.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .bottom, spacing: 18) {
                    made.frame(minWidth: 150)
                    initials.frame(width: 110)
                }
                VStack(alignment: .leading, spacing: 12) { made; initials }
            }
            TapeLine(title: Copy.text("place.location")) {
                PlaceField(selection: draft.place, thing: draft.id) { draft.place = $0 }
            }
            if book.list.spot(of: draft.place) != nil {
                Button { isLooking = true } label: {
                    Label(Copy.text("place.where"), systemImage: "mappin.and.ellipse")
                        .font(Tape.marker(20))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .foregroundStyle(Tape.pen)
                .sheet(isPresented: $isLooking) { WhereIsIt(name: draft.name, place: draft.place) }
            }
            line("stock.note", .note, text: $draft.note, size: 22, hint: "stock.note.example").submitLabel(.done)
        }
    }

    private var made: some View {
        TapeLine(title: Copy.text("stock.made")) { DayField(day: $draft.made, last: draft.lastDay()) }
    }

    private var initials: some View {
        line("stock.initials", .initials, text: $draft.initials, size: 24, hint: "stock.initials.example")
            .textInputAutocapitalization(.characters)
            .submitLabel(.next)
            .onSubmit { focus = .note }
    }

    private func line(_ name: String, _ entry: Entry, text: Binding<String>, size: CGFloat, hint: String) -> some View {
        TapeLine(title: Copy.text(name), isWriting: focus == entry, letters: text.wrappedValue.count) {
            self.entry(name, entry, text: text, size: size, hint: hint)
        }
    }

    private func entry(_ name: String, _ entry: Entry, text: Binding<String>, size: CGFloat, hint: String) -> some View {
        TextField("", text: text, prompt: Text(Copy.text(hint)).foregroundStyle(Tape.print))
            .font(Tape.marker(size))
            .autocorrectionDisabled()
            .focused($focus, equals: entry)
            // Typing in a label must not turn light on the pale tape in dark mode.
            .foregroundStyle(Tape.ink)
            .tint(Tape.pen)
            .accessibilityLabel(Copy.text(name))
    }

    private var unit: some View {
        Menu {
            ForEach(LabelConcentration.Unit.allCases, id: \.self) { unit in
                Button(unit.rawValue) { draft.unit = unit }
                    .accessibilityLabel(Copy.text("unit.\(unit.rawValue).other"))
            }
        } label: {
            HStack(spacing: 6) {
                Text(draft.unit.rawValue).font(Tape.marker(24))
                Image(systemName: "chevron.up.chevron.down").font(.caption.bold()).foregroundStyle(Tape.pen)
            }
            .foregroundStyle(Tape.ink)
            .fixedSize()
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(Copy.text("calc.unit", Copy.text("stock.concentration")))
        .accessibilityValue(Copy.text("unit.\(draft.unit.rawValue).other"))
    }
}

private extension StockEditor.Entry {
    var next: Self? {
        switch self {
        case .name: .number
        case .number: .initials
        case .initials: .note
        case .note: nil
        }
    }
}

/// A date that may be missing. An old bottle shows a button to add one, and never a guess.
private struct DayField: View {
    @Binding var day: CalendarDay?
    let last: CalendarDay

    var body: some View {
        if let day {
            HStack {
                DatePicker(
                    Copy.text("stock.made"), selection: Binding(get: { day.date() }, set: { self.day = CalendarDay($0) }),
                    // Up to the end of the last day, because the picker works with moments.
                    in: ...last.date().addingTimeInterval(11 * 3600), displayedComponents: .date
                )
                .labelsHidden()
                .tint(Tape.pen)
                // The tape is pale in dark mode too.
                .environment(\.colorScheme, .light)
                Spacer(minLength: 0)
                Button { self.day = nil } label: {
                    Image(systemName: "xmark").font(.subheadline.bold()).frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel(Copy.text("stock.made.clear"))
            }
        } else {
            Button { day = .today } label: {
                Label(Copy.text("stock.made.add"), systemImage: "calendar").font(Tape.marker(20))
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(Tape.pen)
        }
    }
}

/// Lets `.sheet(item:)` open on a draft.
extension StockDraft: Identifiable {}
