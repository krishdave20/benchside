import SwiftUI

/// What one reaction takes, how many there are, and the extra.
struct MixForm: View {
    @Binding var sheet: MixSheet
    let outcome: MixSheet.Outcome
    /// The plate it is for, if there is one.
    var plate: PlateMap?
    @Binding var offer: UndoOffer?
    @Binding var isTyping: Bool

    private enum Entry: Hashable { case title, name(UUID), volume(UUID), reactions, extra }

    @FocusState private var focus: Entry?
    @Environment(\.dynamicTypeSize) private var typeSize
    private let text = CalculationText()

    var body: some View {
        Group {
            field("mix.name", $sheet.typedName, .title).autocorrectionDisabled()
            Text(Copy.text("mix.one")).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
            ForEach($sheet.reagents) { reagent($0) }
            Button(action: add) { Label(Copy.text("mix.add"), systemImage: "plus").frame(maxWidth: .infinity) }
                .buttonStyle(InkButtonStyle())
            if sheet.reagents.allSatisfy(\.isBlank) { PasteLink(job: list) { offer = $0 } }
            amounts.sketchCard()
            problem
            Button {
                focus = nil
                sheet.isMixing = true
            } label: {
                Text(Copy.text("mix.start")).frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
            .disabled(!isDone)
            .opacity(isDone ? 1 : 0.5)
        }
        .onChange(of: focus) { isTyping = focus != nil }
        .onDisappear { isTyping = false }
        .toolbar {
            // The number pad has no return button.
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                if let next { Button(Copy.text("calc.next")) { focus = next } }
                Button(Copy.text("calc.done")) { focus = nil }.fontWeight(.bold)
            }
        }
    }

    private var isDone: Bool { if case .done = outcome { true } else { false } }

    // MARK: Reagents

    private func add() {
        let new = MixSheet.Reagent()
        sheet.reagents.append(new)
        focus = .name(new.id)
    }

    private var list: PasteJob {
        let sheet = $sheet
        return .parts(.mix, names: { sheet.wrappedValue.reagents.map(\.name).filter { !$0.isBlank } }) { parts in
            let before = sheet.wrappedValue.reagents
            sheet.wrappedValue.reagents = before.filter { !$0.isBlank } + parts.compactMap { MixSheet.Reagent(pasted: $0.name, $0.number, $0.unit) }
            return { sheet.wrappedValue.reagents = before }
        }
    }

    private func remove(_ reagent: MixSheet.Reagent) {
        guard let index = sheet.reagents.firstIndex(where: { $0.id == reagent.id }) else { return }
        sheet.reagents.remove(at: index)
        guard !reagent.isBlank else { return }
        let sheet = $sheet
        offer = UndoOffer(words: Copy.text("pipette.deleted", reagent.name.nilIfBlank ?? Copy.text("mix.reagent"))) {
            sheet.wrappedValue.reagents.insert(reagent, at: min(index, sheet.wrappedValue.reagents.count))
        }
    }

    private func reagent(_ reagent: Binding<MixSheet.Reagent>) -> some View {
        let id = reagent.wrappedValue.id
        // Said with each field, because every reagent has the same ones.
        let name = reagent.wrappedValue.name.nilIfBlank ?? Copy.text("mix.reagent")
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom, spacing: 8) {
                field("mix.reagent", reagent.name, .name(id)).autocorrectionDisabled()
                Button { remove(reagent.wrappedValue) } label: {
                    Image(systemName: "xmark").font(.headline).frame(width: 48, height: 52).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Copy.text("mix.remove", name))
            }
            HStack(alignment: .bottom, spacing: 10) {
                field("mix.volume", reagent.volume, .volume(id), spoken: Copy.text("mix.volume.of", name)).keyboardType(.decimalPad)
                Text(Volume.Unit.microliters.rawValue).font(Look.number(.headline)).frame(minWidth: 44, minHeight: 52)
                    .accessibilityHidden(true)
            }
            Toggle(Copy.text("mix.perTube"), isOn: reagent.isAddedPerTube).tint(Look.accent).frame(minHeight: 44)
        }
        .sketchCard()
    }

    // MARK: Amounts

    private var amounts: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                field("field.reactions", $sheet.reactions, .reactions).keyboardType(.numberPad)
                wells
            }
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(alignment: .bottom, spacing: 10))
            layout {
                field("field.overage", $sheet.extra, .extra).keyboardType(.decimalPad)
                Menu {
                    ForEach(MixSheet.Extra.allCases, id: \.self) { kind in
                        Button(Copy.text("mix.extra.\(kind.rawValue)")) { sheet.extraKind = kind }
                    }
                } label: {
                    MenuLabel(text: Copy.text("mix.extra.\(sheet.extraKind.rawValue)"))
                }
                .accessibilityLabel(Copy.text("calc.unit", text.name(.overage)))
                .accessibilityValue(Copy.text("mix.extra.\(sheet.extraKind.rawValue)"))
            }
            Text(Copy.text("mix.extra.body")).font(.footnote).foregroundStyle(Look.faintInk)
        }
    }

    /// The plate knows how many it needs. A number that somebody typed only changes if they say so.
    @ViewBuilder private var wells: some View {
        if let count = plate?.reactions {
            if NumberEntry.count(sheet.reactions) == count {
                Text(Copy.text("mix.wells.same")).font(.footnote).foregroundStyle(Look.faintInk)
            } else {
                Button { sheet.reactions = String(count) } label: {
                    Text(SessionText().count("mix.wells.use", count))
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(Look.accent)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func field(_ key: String, _ typed: Binding<String>, _ entry: Entry, spoken: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text(key)).font(.headline).accessibilityHidden(true)
            TextField("", text: typed)
                .font(Look.number(.title3))
                .monospacedDigit()
                .focused($focus, equals: entry)
                .submitLabel(.next)
                .onSubmit { focus = next }
                .inkField(isFocused: focus == entry)
                .accessibilityLabel(spoken ?? Copy.text(key))
        }
    }

    private var next: Entry? {
        let order = [Entry.title] + sheet.reagents.flatMap { [Entry.name($0.id), .volume($0.id)] } + [.reactions, .extra]
        guard let focus, let index = order.firstIndex(of: focus), index + 1 < order.count else { return nil }
        return order[index + 1]
    }

    // MARK: What is wrong

    @ViewBuilder private var problem: some View {
        switch outcome {
        case .unreadable(let name): message(Copy.text("calc.unreadable", name))
        case .refused(let error): message(text.error(error))
        case .incomplete: Text(Copy.text("mix.incomplete")).foregroundStyle(Look.faintInk)
        case .done: EmptyView()
        }
    }

    private func message(_ words: String) -> some View {
        Label(words, systemImage: "exclamationmark.triangle.fill")
            .font(.headline)
            .symbolRenderingMode(.multicolor)
            .sketchCard()
    }
}
