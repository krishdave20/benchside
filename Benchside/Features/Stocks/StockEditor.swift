import SwiftUI

/// The form for one bottle. The label is read back in the drawing's mood, not in words: the
/// bottle looks happy once everything on it makes sense.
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
    private let text = StockText()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Labware(kind: .bottle, mood: isComplete ? .happy : .calm)
                        .frame(height: 110)
                        .frame(maxWidth: .infinity)
                    fields.sketchCard()
                    if let problem {
                        Label(text.problem(problem), systemImage: "exclamationmark.triangle.fill")
                            .font(.headline)
                            .symbolRenderingMode(.multicolor)
                            .sketchCard()
                    }
                    Button(action: save) { Text(Copy.text("stock.save")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                    if let bottle = draft.id.flatMap({ shelf[$0] }) {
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

    private func save() {
        do {
            let stock = try draft.stock(among: shelf.items)
            let before = shelf[stock.id]?.location
            shelf.put(stock)
            if let place = stock.location, place != before { book.use(place) }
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
        VStack(alignment: .leading, spacing: 16) {
            field("stock.name", hint: "stock.name.hint") {
                TextField("", text: $draft.name)
                    .autocorrectionDisabled()
                    .submitLabel(.next)
                    .onSubmit { focus = .number }
                    .focused($focus, equals: .name)
                    .inkField(isFocused: focus == .name)
                    .accessibilityLabel(Copy.text("stock.name"))
            }
            field("stock.concentration") {
                HStack(spacing: 10) {
                    TextField("", text: $draft.number)
                        .font(Look.number(.title3))
                        .monospacedDigit()
                        .keyboardType(.decimalPad)
                        .focused($focus, equals: .number)
                        .inkField(isFocused: focus == .number)
                        .accessibilityLabel(Copy.text("stock.concentration"))
                    unit
                }
            }
            field("place.location") { LocationField(selection: draft.location) { draft.location = $0 } }
            field("stock.made") { DayField(day: $draft.made, last: draft.lastDay()) }
            field("stock.initials", hint: "stock.initials.hint") {
                TextField("", text: $draft.initials)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.next)
                    .onSubmit { focus = .note }
                    .focused($focus, equals: .initials)
                    .inkField(isFocused: focus == .initials)
                    .accessibilityLabel(Copy.text("stock.initials"))
            }
            field("stock.note", hint: "stock.note.hint") {
                TextField("", text: $draft.note)
                    .submitLabel(.done)
                    .focused($focus, equals: .note)
                    .inkField(isFocused: focus == .note)
                    .accessibilityLabel(Copy.text("stock.note"))
            }
        }
    }

    private func field(_ name: String, hint: String? = nil, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text(name)).font(.headline).accessibilityHidden(true)
            content()
            if let hint { Text(Copy.text(hint)).font(.footnote).foregroundStyle(Look.faintInk) }
        }
    }

    private var unit: some View {
        Menu {
            ForEach(LabelConcentration.Unit.allCases, id: \.self) { unit in
                Button(unit.rawValue) { draft.unit = unit }
                    .accessibilityLabel(Copy.text("unit.\(unit.rawValue).other"))
            }
        } label: {
            MenuLabel(text: draft.unit.rawValue)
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
                Spacer(minLength: 0)
                Button { self.day = nil } label: {
                    Image(systemName: "xmark").font(.headline).frame(width: 48, height: 48).contentShape(Rectangle())
                }
                .accessibilityLabel(Copy.text("stock.made.clear"))
            }
        } else {
            Button { day = .today } label: {
                Label(Copy.text("stock.made.add"), systemImage: "calendar")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(Look.accent)
        }
    }
}

/// Lets `.sheet(item:)` open on a draft.
extension StockDraft: Identifiable {}
