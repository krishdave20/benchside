import SwiftUI

/// A tube size that is being typed in. No views, so tests reach it.
struct TubeDraft: Equatable, Identifiable {
    enum Problem: String, Error, CaseIterable { case noSize, unreadable, notPositive, twin }

    var size = ""
    var unit = Volume.Unit.milliliters
    let id: UUID
    let isNew: Bool

    init() {
        id = UUID()
        isNew = true
    }

    init(_ tube: Tube, locale: Locale = .autoupdatingCurrent) {
        id = tube.id
        isNew = false
        unit = tube.size.value(in: .milliliters) < 1 - 1e-9 ? .microliters : .milliliters
        size = NumberEntry.text(tube.size.value(in: unit), locale: locale)
    }

    func tube(among others: [Tube], locale: Locale = .autoupdatingCurrent) throws -> Tube {
        guard let typed = size.nilIfBlank else { throw Problem.noSize }
        guard let number = NumberEntry.read(typed, locale: locale) else { throw Problem.unreadable }
        guard number > 0 else { throw Problem.notPositive }
        let tube = Tube(id: id, size: Volume(number, unit))
        // Rounding aside, since 0.5 mL and 500 µL are the same tube.
        let isTaken = others.contains { $0.id != id && abs($0.size / tube.size - 1) < 1e-9 }
        guard !isTaken else { throw Problem.twin }
        return tube
    }
}

/// The form for one size.
struct TubeEditor: View {
    @State var draft: TubeDraft
    var deleted: (UndoOffer) -> Void = { _ in }

    @Environment(ItemKeeper<Tube>.self) private var tubes
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isTyping: Bool
    @State private var problem: TubeDraft.Problem?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Copy.text("tube.size")).font(.headline).accessibilityHidden(true)
                        HStack(spacing: 10) {
                            TextField("", text: $draft.size)
                                .font(Look.number(.title3))
                                .monospacedDigit()
                                .keyboardType(.decimalPad)
                                .focused($isTyping)
                                .inkField(isFocused: isTyping)
                                .accessibilityLabel(Copy.text("tube.size"))
                            UnitMenu(unit: $draft.unit, name: Copy.text("tube.size"))
                        }
                    }
                    .sketchCard()
                    if let problem {
                        Label(Copy.text("tube.problem.\(problem.rawValue)"), systemImage: "exclamationmark.triangle.fill")
                            .font(.headline)
                            .symbolRenderingMode(.multicolor)
                            .sketchCard()
                    }
                    Button(action: save) { Text(Copy.text("tube.save")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                    if let saved = tubes[draft.id] {
                        Button {
                            deleted(tubes.delete(saved))
                            dismiss()
                        } label: {
                            Label(Copy.text("tube.delete"), systemImage: "trash").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(InkButtonStyle())
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text(draft.isNew ? "tube.new" : "tube.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("pipette.cancel")) { dismiss() } }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(Copy.text("calc.done")) { isTyping = false }.fontWeight(.bold)
                }
            }
        }
        .tint(Look.accent)
        .presentationDetents([.medium, .large])
        .onChange(of: draft) { problem = nil }
        .sensoryFeedback(.warning, trigger: problem) { _, new in new != nil }
    }

    private func save() {
        do {
            tubes.put(try draft.tube(among: tubes.items))
            dismiss()
        } catch {
            problem = error as? TubeDraft.Problem
            if let problem { AccessibilityNotification.Announcement(Copy.text("tube.problem.\(problem.rawValue)")).post() }
        }
    }
}

extension ItemKeeper<Tube> {
    /// Deletes a size, and says how to get it back.
    func delete(_ tube: Tube) -> UndoOffer {
        remove(tube.id)
        let size = QuantityText().screen(.volume(tube.size), field: .volume)
        return UndoOffer(words: Copy.text("pipette.deleted", size)) { [self] in put(tube) }
    }
}

/// The sizes somebody mixes in, under their pipettes.
struct TubeRows: View {
    @Binding var editing: TubeDraft?
    @Binding var offer: UndoOffer?
    @Environment(ItemKeeper<Tube>.self) private var tubes
    private let quantities = QuantityText()

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text("tube.title")).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
            Text(Copy.text("tube.body")).foregroundStyle(Look.faintInk)
        }
        .onPage()
        if let notice = tubes.notice { KitNotice(notice: notice) }
        let sorted = tubes.items.sorted { $0.size < $1.size }
        ForEach(Array(sorted.enumerated()), id: \.element.id) { index, tube in
            Button { editing = TubeDraft(tube) } label: {
                HStack(spacing: 14) {
                    Labware(kind: .tube, isStill: true).frame(width: 34, height: 44)
                    Text(quantities.screen(.volume(tube.size), field: .volume)).font(Look.number(.title3)).monospacedDigit()
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(quantities.spoken(.volume(tube.size), field: .volume))
            .accessibilityHint(Copy.text("tube.edit.hint"))
            .swipeActions {
                Button(role: .destructive) { offer = tubes.delete(tube) } label: {
                    Label(Copy.text("tube.delete"), systemImage: "trash")
                }
            }
            .onSheet(row: index, of: sorted.count)
        }
        Button { editing = TubeDraft() } label: {
            Label(Copy.text("tube.add"), systemImage: "plus").frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle())
        .onPage()
    }
}
