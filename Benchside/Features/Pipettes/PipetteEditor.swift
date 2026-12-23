import SwiftUI

/// The form for one pipette: the range printed on it, and a name and color if they help.
struct PipetteEditor: View {
    @State var draft: PipetteDraft
    /// Gets the way back if the pipette is deleted here, for the screen underneath to show.
    var deleted: (UndoOffer) -> Void = { _ in }

    private enum Entry { case name, smallest, largest }

    @Environment(ItemKeeper<Pipette>.self) private var rack
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @FocusState private var focus: Entry?
    @State private var problem: PipetteDraft.Problem?
    private let text = PipetteText()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 18) {
                        range
                        field("pipette.name", .name, $draft.name, prompt: Copy.text("calc.optional"))
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                        colors
                    }
                    .sketchCard()
                    if let problem {
                        Label(text.problem(problem), systemImage: "exclamationmark.triangle.fill")
                            .font(.headline)
                            .symbolRenderingMode(.multicolor)
                            .sketchCard()
                    }
                    Button(action: save) { Text(Copy.text("pipette.save")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                    if let saved = rack[draft.id] {
                        Button {
                            deleted(rack.delete(saved))
                            dismiss()
                        } label: {
                            Label(Copy.text("pipette.delete"), systemImage: "trash").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(InkButtonStyle())
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text(draft.isNew ? "pipette.new" : "pipette.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("pipette.cancel")) { dismiss() } }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    if focus == .smallest { Button(Copy.text("calc.next")) { focus = .largest } }
                    Button(Copy.text("calc.done")) { focus = nil }.fontWeight(.bold)
                }
            }
        }
        .tint(Look.accent)
        .onChange(of: draft) { problem = nil }
        .sensoryFeedback(.warning, trigger: problem) { _, new in new != nil }
        .sensoryFeedback(.selection, trigger: draft.color)
    }

    private func save() {
        do {
            rack.put(try draft.pipette(among: rack.items))
            dismiss()
        } catch {
            problem = error as? PipetteDraft.Problem
            if let problem { AccessibilityNotification.Announcement(text.problem(problem)).post() }
        }
    }

    // MARK: Fields

    @ViewBuilder private var range: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14)) : AnyLayout(HStackLayout(alignment: .bottom, spacing: 12))
        layout {
            field("pipette.smallest", .smallest, $draft.smallest).keyboardType(.decimalPad)
            field("pipette.largest", .largest, $draft.largest).keyboardType(.decimalPad)
            UnitMenu(unit: $draft.unit, name: Copy.text("pipette.range.name"))
        }
    }

    private func field(_ key: String, _ entry: Entry, _ typed: Binding<String>, prompt: String = "") -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text(key)).font(.headline).accessibilityHidden(true)
            TextField("", text: typed, prompt: Text(prompt).foregroundStyle(Look.faintInk))
                .font(Look.number(.title3))
                .monospacedDigit()
                .focused($focus, equals: entry)
                .inkField(isFocused: focus == entry)
                .accessibilityLabel(Copy.text(key))
        }
    }

    // MARK: Colors

    private var colors: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Copy.text("pipette.color")).font(.headline).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 150 : 84), spacing: 10)], spacing: 10) {
                swatch(nil)
                ForEach(Pipette.Color.allCases, id: \.self) { swatch($0) }
            }
        }
    }

    /// The name is under every color, and the chosen one has a check mark as well as a thick edge.
    private func swatch(_ color: Pipette.Color?) -> some View {
        let isChosen = draft.color == color
        return Button { draft.color = color } label: {
            VStack(spacing: 4) {
                PipetteDrawing(color: color).frame(height: 44)
                HStack(spacing: 4) {
                    if isChosen { Image(systemName: "checkmark").font(.caption.bold()) }
                    Text(color.map(text.color) ?? Copy.text("pipette.color.none"))
                }
                .font(.system(.footnote, design: .rounded, weight: .semibold))
            }
            .padding(8)
            .frame(maxWidth: .infinity, minHeight: 76)
            .background { SketchBox(corner: 14).fill(isChosen ? Look.highlighter.opacity(0.35) : .clear) }
            .overlay { SketchBox(corner: 14).stroke(Look.ink, lineWidth: isChosen ? Look.line : 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(color.map(text.color) ?? Copy.text("pipette.color.none"))
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
    }
}

/// µL or mL, for things that are entered once.
struct UnitMenu: View {
    @Binding var unit: Volume.Unit
    let name: String

    var body: some View {
        Menu {
            ForEach([Volume.Unit.microliters, .milliliters], id: \.self) { choice in
                Button(choice.rawValue) { unit = choice }.accessibilityLabel(Copy.text("unit.\(choice.rawValue).other"))
            }
        } label: {
            MenuLabel(text: unit.rawValue)
        }
        .accessibilityLabel(Copy.text("calc.unit", name))
        .accessibilityValue(Copy.text("unit.\(unit.rawValue).other"))
    }
}
