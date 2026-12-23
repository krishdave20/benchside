import SwiftUI

/// One thing from the list: what was understood, what is missing with a field for it, and a way to
/// skip it.
struct PasteCard: View {
    @Binding var sheet: PasteSheet
    let item: PastePlan.Item
    let text: PasteText

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                words
                if !item.isSkipped { questions }
            }
            Spacer(minLength: 0)
            if item.canAdd { skip }
        }
        .sketchCard()
        .opacity(item.isSkipped ? 0.6 : 1)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !item.name.isEmpty { Text(item.name).font(Look.title(.headline)).strikethrough(item.isSkipped) }
            if let thing = item.thing, let detail = text.detail(thing) {
                Text(detail).font(.subheadline).accessibilityLabel(text.detail(thing, spoken: true) ?? detail)
            } else if item.thing == nil, !item.rest.isEmpty {
                Text(item.rest.joined(separator: "; ")).font(.subheadline)
            }
            ForEach(item.notices, id: \.self) { notice in
                Label(text.notice(notice), systemImage: "info.circle").labelStyle(.tight).font(.subheadline.weight(.semibold))
            }
            if !item.leftOut.isEmpty {
                Text(Copy.text("paste.leftOut.row", item.leftOut.joined(separator: "; "))).font(.footnote).foregroundStyle(Look.faintInk)
            }
            if item.isSkipped { Text(Copy.text("paste.skipped")).font(.footnote).foregroundStyle(Look.faintInk) }
        }
        .monospacedDigit()
        .fixedSize(horizontal: false, vertical: true)
    }

    private var skip: some View {
        Button { sheet.skip(item.id, !item.isSkipped) } label: {
            Image(systemName: item.isSkipped ? "plus" : "xmark").font(.headline).foregroundStyle(Look.faintInk)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Copy.text(item.isSkipped ? "paste.row.back" : "paste.row.skip", item.name))
    }

    // MARK: What is missing

    private var answers: [PasteField: String] { sheet.answers[item.id] ?? [:] }

    /// The fields stay once something is typed, also when the row is fine by then.
    @ViewBuilder private var questions: some View {
        if let need = item.need { ProblemLabel(text: text.need(need)) }
        if item.need == .name || answers[.name] != nil {
            TextField("", text: answer(.name))
                .autocorrectionDisabled()
                .inkField()
                .accessibilityLabel(text.field(.name))
        }
        if item.need.map({ $0 != .name }) ?? false || item.notices.contains(.noStrength) || answers[.amount] != nil || answers[.unit] != nil { amount }
    }

    private var amount: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("", text: answer(.amount, or: number))
                .keyboardType(.decimalPad)
                .font(Look.number(.title3))
                .inkField()
                .accessibilityLabel(text.field(.amount))
            PasteUnitMenu(units: text.kind.units, unit: Binding(get: { answers[.unit] }, set: { sheet.answer(item.id, .unit, $0) }))
        }
    }

    /// The number that was read, if only its unit is open.
    private var number: String {
        switch item.need {
        case .unit(let number), .percent(let number): NumberEntry.text(number)
        default:
            // Once the unit is picked, the row is fine and the need is gone.
            sheet.table.rows.first { $0.id == item.id }.flatMap { row in
                if case .read(let number, _, _) = sheet.amount(row) { NumberEntry.text(number) } else { nil }
            } ?? ""
        }
    }

    private func answer(_ field: PasteField, or shown: String = "") -> Binding<String> {
        Binding {
            answers[field] ?? shown
        } set: { typed in
            // A field that is only tapped sets its own text again. That is no answer.
            if answers[field] != nil || typed != shown { sheet.answer(item.id, field, typed) }
        }
    }
}

/// The units a list can have. None is picked until the person does.
struct PasteUnitMenu: View {
    let units: [String]
    @Binding var unit: String?

    var body: some View {
        Menu {
            ForEach(units, id: \.self) { choice in
                Button(choice) { unit = choice }.accessibilityLabel(Copy.text("unit.\(choice).other"))
            }
        } label: {
            MenuLabel(text: unit ?? Copy.text("recipe.part.unit"))
        }
        .accessibilityLabel(Copy.text("recipe.part.unit"))
        .accessibilityValue(unit.map { Copy.text("unit.\($0).other") } ?? "")
    }
}
