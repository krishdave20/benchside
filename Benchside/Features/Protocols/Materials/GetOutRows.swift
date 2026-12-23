import SwiftUI

/// What to get out, by where it is kept, to tick off. Used before a run and on its first step.
struct GetOutRows: View {
    let source: MaterialDesk.Source
    @Environment(MaterialDesk.self) private var materials: MaterialDesk?

    var body: some View {
        if let materials {
            let list = materials.list(source)
            VStack(alignment: .leading, spacing: 18) {
                ForEach(list.groups) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(MaterialText(materials: materials).title(group.kind, hasBottles: list.hasBottles))
                            .font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
                        InkSheet(items: group.rows, hasIcon: false) { row in
                            GetOutRow(row: row, group: group.kind, source: source, materials: materials)
                        }
                    }
                }
            }
        }
    }
}

private struct GetOutRow: View {
    let row: GetOutList.Row
    let group: GetOutList.Group.Kind
    let source: MaterialDesk.Source
    let materials: MaterialDesk
    private let text = ProtocolText()

    var body: some View {
        let isTicked = materials.isTicked(row.material, source)
        HStack(spacing: 4) {
            Button { materials.toggle(row, source) } label: {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Image(systemName: isTicked ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(Look.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.material.name).font(.headline).strikethrough(isTicked)
                        ForEach(details(spoken: false), id: \.self) { Text($0).font(.subheadline).foregroundStyle(Look.faintInk) }
                    }
                    .multilineTextAlignment(.leading)
                    .monospacedDigit()
                }
                .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(([row.material.name] + details(spoken: true)).joined(separator: ", "))
            .accessibilityAddTraits(isTicked ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { materials.toggle(row, source) }
            .buzzes(.selection, trigger: isTicked)
            menu
        }
        .padding(.leading, 18)
        .padding(.trailing, 8)
        .padding(.vertical, 4)
    }

    /// The amount the protocol asks for, then the bottle.
    private func details(spoken: Bool) -> [String] {
        let words = MaterialText(materials: materials)
        let root: Location? = if case .place(let place) = group { place } else { nil }
        let bottle = row.bottle.map { words.line($0, spoken: spoken, inside: root) }
            ?? (row.fits.isEmpty ? nil : words.count(row.fits.count))
        let low = row.bottle == nil && row.fits.isEmpty && materials.isLow(row.material.name) ? Copy.text("getout.low") : nil
        return [text.material(row.material, spoken: spoken).nilIfBlank, bottle, low].compactMap(\.self)
    }

    /// Which bottle, if there are several. The low list, if there is none.
    @ViewBuilder private var menu: some View {
        if row.fits.count > 1 {
            Menu {
                let words = StockText(places: materials.book.list)
                ForEach(row.fits) { stock in
                    Button { materials.pick(stock, for: row.material, source) } label: {
                        if stock.id == row.bottle?.id { Label(words.label(stock), systemImage: "checkmark") } else { Text(words.label(stock)) }
                    }
                }
                if row.bottle != nil { Button(Copy.text("getout.none")) { materials.pick(nil, for: row.material, source) } }
            } label: { icon("chevron.up.chevron.down") }
                .accessibilityLabel(Copy.text("getout.pick", row.material.name))
        } else if row.bottle == nil {
            let item = materials.lab.lowList.item(row.material.name)
            Menu {
                if let item {
                    Button(Copy.text("getout.low.remove"), systemImage: "minus") { materials.lab.low.remove(item.id) }
                } else {
                    Button(Copy.text("getout.low.add"), systemImage: "plus") { materials.lab.runningLow(row.material.name, on: materials.today) }
                }
            } label: { icon("ellipsis") }
                .accessibilityLabel(Copy.text("getout.more", row.material.name))
        }
    }

    private func icon(_ name: String) -> some View {
        Image(systemName: name).font(.headline).foregroundStyle(Look.accent).frame(width: 48, height: 48).contentShape(Rectangle())
    }
}
