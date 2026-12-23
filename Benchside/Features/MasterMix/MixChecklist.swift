import SwiftUI

/// The list at the bench: a large row for each reagent, ticked as it goes in.
struct MixChecklist: View {
    @Binding var sheet: MixSheet
    let plan: MixSheet.Plan
    /// The plate it is for, if there is one.
    var plate: PlateMap?
    @State private var line = Int.random(in: 1...3)
    @Environment(ItemKeeper<Pipette>.self) private var rack
    @Environment(ItemKeeper<Tube>.self) private var tubes
    private let text = CalculationText()

    private var kit: BenchKit { BenchKit(pipettes: rack.items, tubes: tubes.items) }

    var body: some View {
        let found = kit.looksOff(plan.record)
        Group {
            VStack(alignment: .leading, spacing: 4) {
                Text(Copy.text("mix.list")).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
                Text(plan.progress(of: sheet))
                    .monospacedDigit()
                    .foregroundStyle(Look.faintInk)
            }
            if let plate { MixWellsNote(mix: sheet, plate: plate) }
            LooksOffLine(found: found)
            ForEach(plan.record.warnings(besides: found), id: \.self) { warning in
                Label(text.warning(warning), systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .symbolRenderingMode(.multicolor)
            }
            InkSheet(items: plan.rows) { row in
                Button { sheet.toggle(row) } label: { MixRow(row: row, state: sheet.state(of: row), kit: kit) }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel(MixRow.words(row, kit))
                    .accessibilityValue(stateWords(sheet.state(of: row)))
            }
            strays
            if sheet.isAllIn(plan) {
                HStack(spacing: 14) {
                    Labware(kind: .tube, mood: .happy).frame(width: 64, height: 84)
                    Text(Copy.text("mix.done.\(line)")).font(Look.title(.headline))
                }
                .accessibilityElement(children: .combine)
            }
            tube
            KeepLine(answer: sheet.entry(plan), kept: $sheet.kept)
            Button { sheet.isMixing = false } label: { Text(Copy.text("mix.change")).frame(maxWidth: .infinity) }
                .buttonStyle(InkButtonStyle())
        }
        .buzzes(.selection, trigger: sheet.added)
        .buzzes(.success, trigger: sheet.isAllIn(plan)) { _, isAllIn in isAllIn }
    }

    private func stateWords(_ state: MixSheet.State) -> String {
        switch state {
        case .waiting: Copy.text("mix.waiting")
        case .isIn: Copy.text("mix.in")
        case .changed(let before):
            Copy.text("mix.changed", text.quantities.spoken(.volume(before), field: .componentVolume, precision: .result))
        }
    }

    /// Went in, and was then taken off the list. The tube still has it.
    @ViewBuilder private var strays: some View {
        ForEach(Array(sheet.strays(plan).enumerated()), id: \.offset) { _, stray in
            Label(
                Copy.text("mix.stray", stray.name, text.quantities.screen(.volume(stray.volume), field: .componentVolume, precision: .result)),
                systemImage: "questionmark.circle")
                .font(.callout)
        }
    }

    // MARK: Each tube

    /// What goes into every tube afterwards. Nothing here is ticked, because it is done many times.
    private var tube: some View {
        let mix = plan.record.results.filter { $0.field == .mixPerTube }
        let own = plan.record.inputs.filter { $0.field == .addedPerTube }
        return VStack(alignment: .leading, spacing: 14) {
            Text(Copy.text("mix.tube")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
            ForEach(Array((mix + own).enumerated()), id: \.offset) { _, item in
                let label = item.field == .mixPerTube ? Copy.text("mix.title") : item.name ?? ""
                VStack(alignment: .leading, spacing: 4) {
                    LabeledContent(label) {
                        Text(text.quantities.screen(item.value, field: item.field, precision: .result))
                            .font(Look.number(.title3)).monospacedDigit().foregroundStyle(Look.ink)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(label)
                    .accessibilityValue(text.quantities.spoken(item.value, field: item.field, precision: .result))
                    PipetteHint(item: item, label: label, kit: kit)
                }
            }
        }
        .sketchCard()
    }
}

/// Says that a mix and its plate no longer go together, since either can change after the other.
struct MixWellsNote: View {
    let mix: MixSheet
    let plate: PlateMap

    var body: some View {
        if let found = mix.mismatch(with: plate) {
            Label(Copy.text("mix.wells.differ", String(found.wells), String(found.reactions)), systemImage: "questionmark.circle")
                .font(.callout)
        }
    }
}

/// One reagent. A tick, a word and the ring all say whether it is in.
private struct MixRow: View {
    let row: MixSheet.Plan.Row
    let state: MixSheet.State
    let kit: BenchKit
    @Environment(\.atBench) private var atBench
    private let quantities = QuantityText()

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title.weight(.semibold))
                .foregroundStyle(Look.accent)
                .iconColumn(38)
            VStack(alignment: .leading, spacing: 4) {
                Text(row.name).font(.system(.headline, design: .rounded, weight: .semibold))
                Text(screen(row.volume)).font(Look.number(.title)).monospacedDigit()
                PipetteHint(item: row.item, label: row.name, kit: kit)
                if let words { Text(words).font(.subheadline).foregroundStyle(Look.faintInk) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(minHeight: atBench ? 96 : 76)
        .contentShape(Rectangle())
    }

    private var symbol: String {
        switch state {
        case .waiting: "circle"
        case .isIn: "checkmark.circle.fill"
        case .changed: "exclamationmark.circle"
        }
    }

    private var words: String? {
        switch state {
        case .waiting: nil
        case .isIn: Copy.text("mix.in")
        case .changed(let before): Copy.text("mix.changed", screen(before))
        }
    }

    private func screen(_ volume: Volume) -> String {
        quantities.screen(.volume(volume), field: .componentVolume, precision: .result)
    }

    /// Everything on the row but the tick, for VoiceOver.
    static func words(_ row: MixSheet.Plan.Row, _ kit: BenchKit) -> String {
        let volume = QuantityText().spoken(.volume(row.volume), field: .componentVolume, precision: .result)
        return ["\(row.name), \(volume)", PipetteText().names(for: row.item, in: kit)].compactMap(\.self).joined(separator: ". ")
    }
}
