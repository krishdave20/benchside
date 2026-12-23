import SwiftUI

/// The answer in one line, shown above the number pad. The full record is under the form.
struct CalculatorPeek: View {
    let outcome: CalculatorForm.Outcome
    let unreadable: String?
    /// The saved bottle in use. An answer from a bottle always says which one.
    var bottle: Stock?
    var kit = BenchKit()

    private let text = CalculationText()

    var body: some View {
        switch outcome {
        case .incomplete: EmptyView()
        case .unreadable: problem(unreadable ?? "")
        case .refused(let error): problem(text.error(error))
        case .done(let record):
            if let main = record.results.first { answer(main, record) }
        }
    }

    private func answer(_ item: RecordedItem, _ record: CalculationRecord) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            number(item, record)
            if let bottle { Text(Copy.text("stock.from", StockText().label(bottle))).font(.footnote) }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .strip()
    }

    private func number(_ item: RecordedItem, _ record: CalculationRecord) -> some View {
        let found = kit.looksOff(record)
        return HStack(spacing: 10) {
            Text(text.label(item)).font(.subheadline)
            Spacer(minLength: 8)
            // The reasons are in the record. A number that comes with one must never look clean.
            if !found.isEmpty { Image(systemName: LooksOffLine.symbol) }
            if !record.warnings(besides: found).isEmpty { Image(systemName: "exclamationmark.triangle.fill").symbolRenderingMode(.multicolor) }
            if item.isEstimate { Image(systemName: "plusminus") }
            Text(QuantityText().screen(item.value, field: item.field, precision: .result))
                .font(Look.number(.title2))
                .monospacedDigit()
                .contentTransition(.numericText())
        }
    }

    private func problem(_ message: String) -> some View {
        Label(message, systemImage: "exclamationmark.triangle.fill")
            .font(.subheadline.weight(.semibold))
            .symbolRenderingMode(.multicolor)
            .frame(maxWidth: .infinity, alignment: .leading)
            .strip()
    }
}

private extension View {
    /// VoiceOver reads the full record instead, so this does not repeat it.
    func strip() -> some View {
        padding(.horizontal, 16)
            .padding(.vertical, 10)
            .foregroundStyle(Look.ink)
            .background(Look.card, in: SketchBox(corner: 16))
            .overlay { SketchBox(corner: 16).stroke(Look.ink, lineWidth: Look.line) }
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
            .accessibilityHidden(true)
    }
}
