import Lexicon
import SwiftUI

/// The enzymes or ingredients of a form, and a button for one more.
struct FormRowsView: View {
    @Binding var form: CalculatorForm
    let lexicon: LabLexicon
    var focus: FocusState<FormSpot?>.Binding
    @Environment(ItemKeeper<Stock>.self) private var shelf
    @State private var picking: Picking?

    private struct Picking: Identifiable { let id: Int }

    var body: some View {
        ForEach(form.rows) { row in
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    name(row)
                    if form.rows.count > 1 { remove(row) }
                }
                if !enzymes.isEmpty, form.text(.stockConcentration, row: row.id).isBlank { pick(row) }
                ForEach(form.calculator.rowLines) { line in
                    FormLineView(line: line, form: $form, lexicon: lexicon, focus: focus, row: row.id)
                }
            }
            .padding(.top, 14)
            .overlay(alignment: .top) { Rectangle().fill(Look.ink.opacity(0.25)).frame(height: 1.5) }
        }
        Button {
            form.addRow()
            if let row = form.rows.last { focus.wrappedValue = .name(row: row.id) }
        } label: {
            Label(Copy.text("calc.row.add.\(form.calculator.rawValue)"), systemImage: "plus").frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle())
        .sheet(item: $picking) { row in
            BottlePicker(lexicon: lexicon, stocks: enzymes) { form.use($0, row: row.id) }
        }
    }

    private var enzymes: [Stock] { form.enzymes(among: shelf.items) }

    /// Gone once a strength is there, so it never types over one.
    private func pick(_ row: CalculatorForm.Row) -> some View {
        Button { picking = Picking(id: row.id) } label: {
            Label(Copy.text("stock.offer.pick"), systemImage: "hand.point.up.left.fill").frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle())
    }

    private func name(_ row: CalculatorForm.Row) -> some View {
        let label = Copy.text("calc.row.name.\(form.calculator.rawValue)")
        return TextField(
            "", text: Binding(get: { form.rows.first { $0.id == row.id }?.name ?? "" }, set: { form.rename(row: row.id, to: $0) }),
            prompt: Text(label).foregroundStyle(Look.faintInk))
            .font(.title3)
            // Autocorrect turns EcoRI into other things.
            .autocorrectionDisabled()
            .focused(focus, equals: .name(row: row.id))
            .inkField(isFocused: focus.wrappedValue == .name(row: row.id))
            .accessibilityLabel(label)
    }

    private func remove(_ row: CalculatorForm.Row) -> some View {
        Button { form.removeRow(row.id) } label: {
            Image(systemName: "trash").foregroundStyle(Look.faintInk).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Copy.text("calc.row.remove", form.name(row)))
    }
}
