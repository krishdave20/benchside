import SwiftUI

/// A calculation laid out like a lab record: result, inputs, formula and warnings.
struct RecordView: View {
    let record: CalculationRecord
    let reagent: String?
    /// False during a read-back, when only the inputs are up for checking.
    var showsResult = true

    private let text = CalculationText()

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(text.title(record.kind, reagent: reagent))
                .font(.headline)
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            if showsResult { results }
            inputs
            if showsResult {
                section("record.formula") { Text(record.formula).font(.callout) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
            // Straight under the main number, where it is seen without scrolling.
            if index == 0 {
                ForEach(record.warnings, id: \.self) { warning in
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
                    .foregroundStyle(.secondary)
                    .accessibilityAddTraits(.isHeader)
            }
            content()
        }
    }
}

private struct ResultRow: View {
    let item: RecordedItem
    let label: String
    let isLarge: Bool
    private let quantities = QuantityText()

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.subheadline)
            Text(quantities.screen(item.value, field: item.field, precision: .result))
                .font(isLarge ? .system(.largeTitle, design: .rounded, weight: .bold) : .title2.weight(.semibold))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
            if item.isEstimate {
                Label(Copy.text("record.estimate"), systemImage: "plusminus")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CalculationText().spoken(item, reagent: nil, precision: .result))
        .accessibilityValue(item.isEstimate ? Copy.text("record.estimate") : "")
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
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(spokenValue)
    }

    private var name: some View { Text(label) }

    private var value: some View {
        Text(quantities.screen(item.value, field: item.field, precision: precision))
            .fontWeight(.medium)
            .monospacedDigit()
    }

    private var spokenValue: String {
        let value = quantities.spoken(item.value, field: item.field, precision: precision)
        return item.source.map { "\(value). \(Copy.text("record.source", $0))" } ?? value
    }
}
