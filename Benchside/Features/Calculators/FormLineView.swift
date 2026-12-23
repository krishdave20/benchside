import Lexicon
import SwiftUI

/// A name, a number and a unit, or a name and a menu.
struct FormLineView: View {
    let line: FormLine
    @Binding var form: CalculatorForm
    let lexicon: LabLexicon
    var focus: FocusState<FormSpot?>.Binding
    /// The row of the list this belongs to, or nil.
    var row: Int?

    private var spot: FormSpot { row.map { .row($0, line.field) } ?? .line(line.field) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(name).font(.headline).accessibilityHidden(true)
            if case .choice(let choice) = line.entry {
                menu(choice)
            } else if case .sequence = line.entry {
                sequence
            } else {
                HStack(spacing: 10) {
                    entry
                    unit
                }
            }
        }
    }

    private var name: String {
        if case .choice(let choice) = line.entry { return Copy.text("calc.label.choice.\(choice.rawValue)") }
        return line.label.map { Copy.text($0) } ?? CalculationText().name(line.field)
    }

    private var entry: some View {
        let isWhole = if case .count = line.entry { true } else { false }
        return TextField("", text: typed, prompt: Text(placeholder).foregroundStyle(Look.faintInk))
            .font(Look.number(.title3))
            .monospacedDigit()
            .keyboardType(isWhole ? .numberPad : .decimalPad)
            .focused(focus, equals: spot)
            .inkField(isFocused: focus.wrappedValue == spot)
            .accessibilityLabel(name)
            .accessibilityHint(line.usual.map { $0.isEmpty ? Copy.text("calc.optional") : Copy.text("calc.usual.label", $0) } ?? "")
    }

    /// Letters, over as many lines as they need. Spaces are fine.
    private var sequence: some View {
        TextField("", text: typed, axis: .vertical)
            .font(.system(.title3, design: .monospaced))
            .keyboardType(.asciiCapable)
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .focused(focus, equals: spot)
            .inkField(isFocused: focus.wrappedValue == spot)
            .accessibilityLabel(name)
    }

    /// Never a bare number, which could pass for something that was typed.
    private var placeholder: String {
        guard let usual = line.usual else { return "" }
        return usual.isEmpty ? Copy.text("calc.optional") : Copy.text("calc.usual", usual)
    }

    private var typed: Binding<String> {
        Binding(get: { form.text(line.field, row: row) }, set: { form.setText($0, for: line.field, row: row) })
    }

    @ViewBuilder private var unit: some View {
        if let unit = form.unit(line, row: row), !isUnitless(unit) {
            if line.units.count == 1 {
                Text(symbol(unit)).font(Look.number(.headline)).frame(minWidth: 72, alignment: .leading)
            } else {
                Menu {
                    ForEach(line.units) { choice in
                        Button(symbol(choice)) { form.setUnit(choice, for: line, row: row) }
                    }
                } label: {
                    MenuLabel(text: symbol(unit))
                }
                .accessibilityLabel(Copy.text("calc.unit", name))
                .accessibilityValue(symbol(unit))
            }
        }
    }

    /// The field name already says OD600, A260 or "Split, 1 to".
    private func isUnitless(_ unit: UnitChoice) -> Bool {
        unit.kind == "OpticalDensity" || unit.kind == "Absorbance" || line.field == .splitRatio
    }

    private func symbol(_ unit: UnitChoice) -> String { unit.symbol.trimmingCharacters(in: ["-"]) }

    private func menu(_ choice: FormChoice) -> some View {
        Menu {
            ForEach(Calculator.options(choice, in: lexicon), id: \.self) { option in
                Button(title(option)) { form.pick(option) }
            }
        } label: {
            MenuLabel(text: form.entries.choice.map(title) ?? Copy.text("calc.choose"), fills: true)
        }
        .accessibilityLabel(name)
        .accessibilityValue(form.entries.choice.map(title) ?? "")
    }

    private func title(_ option: String) -> String {
        option == Calculator.otherReagent ? Copy.text("calc.other") : option
    }
}
