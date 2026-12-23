import SwiftUI

/// A calculation laid out like a lab record: result, inputs, formula and warnings.
struct RecordView: View {
    let record: CalculationRecord
    let reagent: String?
    /// False during a read-back, when only the inputs are up for checking.
    var showsResult = true
    /// The figure number of a result, counted since the app was opened.
    var figure: Int?
    /// Names the pipette for each volume, and says what looks off. Left out for an old record, which shows what was saved.
    var kit = BenchKit()

    private let text = CalculationText()

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            caption
                .accessibilityAddTraits(.isHeader)
            if showsResult { results }
            if showsResult { rule }
            inputs
            // A plate map has none.
            if showsResult, !record.formula.isEmpty {
                rule
                section("record.formula") { Text(record.formula).font(.system(.callout, design: .serif)).italic() }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// "Fig. 2" in bold and then the name, as under a figure in a paper.
    private var caption: some View {
        let title = Text(text.title(record.kind, reagent: reagent))
        let number = figure.map { Text(Copy.text("record.figure", String($0)) + " ").fontWeight(.heavy) }
        return (number.map { $0 + title } ?? title).font(.system(.headline, design: .serif, weight: .medium))
    }

    private var rule: some View {
        Line().stroke(Look.faintInk.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1, 5]))
            .frame(height: 2)
            .accessibilityHidden(true)
    }

    // MARK: Results

    /// The wells of a series are a table. Everything else is a headline number.
    private var headline: [RecordedItem] {
        record.results.filter { !(record.kind == .serialDilution && $0.field == .concentration) }
    }

    private var wells: [RecordedItem] {
        record.kind == .serialDilution ? record.results.filter { $0.field == .concentration } : []
    }

    @ViewBuilder private var results: some View {
        ForEach(headline.indices, id: \.self) { index in
            ResultRow(item: headline[index], label: text.label(headline[index], reagent: reagent), isLarge: index == 0)
            PipetteHint(item: headline[index], label: text.label(headline[index], reagent: reagent), kit: kit)
            // Straight under the main number, where it is seen without scrolling.
            if index == 0 {
                let found = kit.looksOff(record)
                LooksOffLine(found: found)
                ForEach(record.warnings(besides: found), id: \.self) { warning in
                    Label(text.warning(warning), systemImage: "exclamationmark.triangle.fill")
                        .font(.callout)
                        .symbolRenderingMode(.multicolor)
                }
            }
        }
        if !wells.isEmpty {
            section("record.steps") {
                ForEach(wells.indices, id: \.self) { index in
                    ValueRow(label: wells[index].name ?? "", item: wells[index], precision: .result)
                }
            }
        }
    }

    private var inputs: some View {
        // A read-back shows only inputs, so it needs no heading.
        section(showsResult ? "record.inputs" : "") {
            ForEach(record.inputs.indices, id: \.self) { index in
                let item = record.inputs[index]
                ValueRow(label: text.label(item, reagent: reagent), item: item, precision: .input)
                    // During a read-back these are the numbers to check, so they are the largest.
                    .font(showsResult ? .body : .title2)
            }
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if !title.isEmpty {
                Text(Copy.text(title))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Look.faintInk)
                    .accessibilityAddTraits(.isHeader)
            }
            content()
        }
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.move(to: CGPoint(x: rect.minX, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
    }
}

private struct ResultRow: View {
    let item: RecordedItem
    let label: String
    let isLarge: Bool
    @ScaledMetric(relativeTo: .largeTitle) private var largeSize = 52
    private let quantities = QuantityText()

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.subheadline)
            // Copied into an order form more often than read.
            if item.field == .reverseComplement { number.textSelection(.enabled) } else { number }
            if item.isEstimate {
                Label(Copy.text("record.estimate"), systemImage: "plusminus")
                    .font(.footnote)
                    .foregroundStyle(Look.faintInk)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CalculationText().spoken(item, reagent: nil, precision: .result))
        .accessibilityValue(item.isEstimate ? Copy.text("record.estimate") : "")
    }

    private var number: some View {
        Text(quantities.screen(item.value, field: item.field, precision: .result))
            .font(isLarge ? .system(size: largeSize, weight: .heavy, design: .rounded) : Look.number(.title2))
            .monospacedDigit()
            .minimumScaleFactor(0.5)
            .background { if isLarge { Color.clear.highlighted() } }
    }
}

/// A name on the left and a number on the right, or stacked when the text is very large.
private struct ValueRow: View {
    let label: String
    let item: RecordedItem
    let precision: QuantityText.Precision
    private let quantities = QuantityText()

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    name
                    Spacer(minLength: 16)
                    value
                }
                VStack(alignment: .leading) {
                    name
                    value
                }
            }
            if let source = item.source {
                Text(Copy.text("record.source", source))
                    .font(.footnote)
                    .foregroundStyle(Look.faintInk)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(spokenValue)
    }

    private var name: some View { Text(label) }

    private var value: some View {
        Text(quantities.screen(item.value, field: item.field, precision: precision))
            .fontDesign(.rounded)
            .fontWeight(.semibold)
            .monospacedDigit()
    }

    private var spokenValue: String {
        let value = quantities.spoken(item.value, field: item.field, precision: precision)
        return item.source.map { "\(value). \(Copy.text("record.source", $0))" } ?? value
    }
}
