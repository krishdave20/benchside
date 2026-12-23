import SwiftUI

/// What has to be asked once for the whole list: which number of a date is the day, the unit of bare
/// numbers, and whether missing locations are made. Each only shows if the list has such a thing.
struct PasteQuestions: View {
    @Binding var sheet: PasteSheet
    let plan: PastePlan
    let text: PasteText

    var body: some View {
        if let question = plan.dayQuestion { day(question).sketchCard() }
        if let number = plan.bareNumber {
            unit(Copy.text("paste.unit.ask", text.number(number)), Copy.text("paste.unit.body"), text.kind.units, $sheet.unit)
        }
        if let number = plan.barePercent {
            unit(
                Copy.text("paste.percent.ask", "\(text.number(number))%"), Copy.text("paste.percent.body"),
                text.kind.units.filter { $0.hasPrefix("%") }, $sheet.percent)
        }
        if !plan.missingPlaces.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(Copy.text("paste.places")).font(.headline)
                Text(plan.missingPlaces.joined(separator: "; ")).font(.subheadline)
                Toggle(Copy.text("paste.places.add"), isOn: $sheet.addsLocations).tint(Look.accent).frame(minHeight: 44)
            }
            .sketchCard()
        }
    }

    private func day(_ question: PastePlan.DayQuestion) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Copy.text("paste.day.ask", question.text)).font(.headline)
            Text(Copy.text("paste.day.body")).font(.subheadline).foregroundStyle(Look.faintInk)
            ForEach(DayOrder.allCases.filter { question.days[$0] != nil }, id: \.self) { order in
                choice(question.days[order].map { StockText().day($0) } ?? "", isPicked: sheet.order == order) { sheet.order = order }
            }
            choice(Copy.text("paste.day.text"), isPicked: sheet.order == nil) { sheet.order = nil }
        }
    }

    private func choice(_ words: String, isPicked: Bool, pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            HStack(spacing: 10) {
                Image(systemName: isPicked ? "checkmark.circle.fill" : "circle").foregroundStyle(Look.accent)
                Text(words).monospacedDigit()
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    private func unit(_ question: String, _ body: String, _ units: [String], _ unit: Binding<String?>) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(question).font(.headline)
                Text(body).font(.subheadline).foregroundStyle(Look.faintInk)
            }
            Spacer(minLength: 0)
            PasteUnitMenu(units: units, unit: unit)
        }
        .sketchCard()
    }
}

/// Which column is what. Folded away unless there are no titles or a column is left out. One that went
/// in the notes keeps its title there.
struct PasteColumns: View {
    @Binding var sheet: PasteSheet
    let text: PasteText
    @State private var isOpen: Bool

    init(sheet: Binding<PasteSheet>, text: PasteText) {
        _sheet = sheet
        self.text = text
        _isOpen = State(initialValue: !sheet.wrappedValue.hasTitles || sheet.wrappedValue.columns.contains { $0.field == .leftOut })
    }

    var body: some View {
        DisclosureGroup(isExpanded: $isOpen) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(sheet.columns) { column in row(column) }
                Toggle(Copy.text("paste.titles"), isOn: Binding(get: { sheet.hasTitles }, set: { sheet.setTitles($0) }))
                    .tint(Look.accent)
                    .frame(minHeight: 44)
            }
            .padding(.top, 8)
        } label: {
            Text(Copy.text("paste.columns")).font(.headline).foregroundStyle(Look.ink)
        }
        .sketchCard()
    }

    private func row(_ column: PasteSheet.Column) -> some View {
        let name = column.title ?? Copy.text("paste.column", String(column.id + 1))
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(name).lineLimit(2)
                if let example = column.example { Text(PasteSheet.oneLine(example)).font(.footnote).foregroundStyle(Look.faintInk).lineLimit(1) }
            }
            Spacer(minLength: 8)
            Menu {
                ForEach(sheet.kind.fields + [.leftOut], id: \.self) { field in
                    Button(text.field(field)) { sheet.set(field, for: column.id) }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(text.field(column.field)).fontWeight(.semibold).multilineTextAlignment(.trailing)
                    Image(systemName: "chevron.up.chevron.down").font(.caption.bold())
                }
                .foregroundStyle(Look.accent)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(name)
            .accessibilityValue(text.field(column.field))
        }
    }
}
