import SwiftUI

/// Every location, each with the ones inside it underneath. It belongs in Settings, My lab.
struct LocationsView: View {
    @Environment(LocationBook.self) private var book
    @State private var editing: LocationDraft?
    @State private var toDelete: Location?
    @State private var offer: UndoOffer?
    private let text = LocationText()

    var body: some View {
        List {
            if let notice = book.keeper.notice { Text(text.notice(notice)).font(.callout).onPage() }
            if book.list.all.isEmpty { empty } else { rows }
            Button { editing = LocationDraft() } label: {
                Label(Copy.text("place.add"), systemImage: "plus").frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
            .onPage()
        }
        .placeSheets(title: Copy.text("place.title"))
        .deletesLocation($toDelete) { offer = $0 }
        .offersUndo($offer)
        .sheet(item: $editing) { draft in LocationEditor(draft: draft, pasted: { offer = $0 }) }
    }

    private var empty: some View {
        VStack(spacing: 14) {
            Labware(kind: .bottle, mood: .asleep).frame(height: 150)
            Text(Copy.text("place.empty.title")).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
            Text(Copy.text("place.empty.body")).foregroundStyle(Look.faintInk)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .onPage()
    }

    private var rows: some View {
        let lines = book.list.outline
        return ForEach(Array(lines.enumerated()), id: \.element.id) { index, line in
            let count = book.count(in: line.id)
            NavigationLink {
                LocationPage(id: line.id) { offer = $0 }
            } label: {
                HStack(spacing: 14) {
                    if let kind = line.location.kind { KindDrawing(kind: kind).frame(width: 40, height: 40) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(line.location.name).font(.system(.title3, design: .rounded, weight: .semibold))
                        if count > 0 { Text(text.count(count)).font(.subheadline).foregroundStyle(Look.faintInk) }
                    }
                }
                .padding(.leading, CGFloat(min(line.depth, 4)) * 20)
                .frame(minHeight: 56, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(book.list.label(line.id) ?? line.location.name)
                .accessibilityValue(count > 0 ? text.count(count) : "")
            }
            .swipeActions {
                // Not marked as destructive: that would take the row away before anyone said yes.
                Button { toDelete = line.location } label: { Label(Copy.text("place.delete"), systemImage: "trash") }
                    .tint(.red)
                Button { editing = LocationDraft(line.location) } label: {
                    Label(Copy.text("place.edit.short"), systemImage: "pencil")
                }
                .tint(Look.accent)
            }
            .onSheet(row: index, of: lines.count)
        }
    }
}
