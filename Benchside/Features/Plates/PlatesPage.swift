import SwiftUI

/// Every plate and rack on the go, and a way to start another.
struct PlatesPage: View {
    @Environment(ItemKeeper<PlateSheet>.self) private var keeper
    @State private var opened: UUID?
    @State private var offer: UndoOffer?
    @State private var line = Int.random(in: 1...2)
    private let text = PlateText()

    var body: some View {
        let sheets = Array(keeper.items.reversed())
        List {
            VStack(alignment: .leading, spacing: 16) {
                if keeper.notice != nil { PlateNotice() }
                if sheets.isEmpty {
                    VStack(spacing: 14) {
                        Labware(kind: .plate, mood: .happy).frame(height: 104)
                        Text(Copy.text("plate.empty.\(line)")).font(Look.title(.title3)).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                }
                Text(Copy.text("plate.new")).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
                KeyGrid(narrowest: 130) {
                    ForEach(PlateFormat.allCases, id: \.self) { format in
                        size(Copy.text("plate.size.wells", String(format.rawValue)), format.shape)
                    }
                    size(Copy.text("plate.new.rack"), .rack)
                }
                .buttonStyle(InkButtonStyle())
            }
            .onPage()
            ForEach(Array(sheets.enumerated()), id: \.element.id) { index, sheet in
                row(sheet).onSheet(row: index, of: sheets.count, hasIcon: false)
            }
        }
        .inkList()
        .navigationTitle(Copy.text("plate.title"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $opened) { PlatePage(id: $0) }
        .offersUndo($offer)
    }

    private func size(_ words: String, _ shape: GridShape) -> some View {
        Button { start(shape) } label: { Text(words).frame(maxWidth: .infinity) }
    }

    private func start(_ shape: GridShape) {
        let new = PlateSheet(shape: shape)
        keeper.put(new)
        opened = new.id
    }

    private func delete(_ sheet: PlateSheet) {
        keeper.remove(sheet.id)
        offer = UndoOffer(words: Copy.text("plate.deleted", text.title(sheet.map))) { [keeper] in keeper.put(sheet) }
    }

    private func row(_ sheet: PlateSheet) -> some View {
        HStack(spacing: 8) {
            Button { opened = sheet.id } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(text.title(sheet.map)).font(.headline)
                    Text("\(text.size(sheet.map.shape)). \(text.progress(sheet.map))")
                        .font(.subheadline).monospacedDigit().foregroundStyle(Look.faintInk)
                }
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            Menu {
                Button(role: .destructive) { delete(sheet) } label: { deleteLabel }
            } label: {
                Image(systemName: "ellipsis").foregroundStyle(Look.faintInk).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Copy.text("plate.more", text.title(sheet.map)))
        }
        .swipeActions { Button(role: .destructive) { delete(sheet) } label: { deleteLabel } }
    }

    private var deleteLabel: some View { Label(Copy.text("plate.delete"), systemImage: "trash") }
}

struct PlateNotice: View {
    var body: some View {
        Label(Copy.text("plate.notSaved"), systemImage: "exclamationmark.triangle.fill")
            .symbolRenderingMode(.multicolor)
            .font(.callout)
    }
}
