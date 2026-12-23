import SwiftUI

/// In a session: the saved bottles that its calculations used, as they were named that day.
struct BottlesUsed: View {
    let session: Session

    var body: some View {
        let bottles = session.bottlesUsed
        if !bottles.isEmpty { SheetTitle("session.bottles") }
        ForEach(Array(bottles.enumerated()), id: \.element.id) { index, bottle in
            BottleUsed(bottle: bottle).onSheet(row: index, of: bottles.count)
        }
    }
}

/// Opens the bottle if it is still on the shelf. Only the saved id counts, never a name that happens
/// to match.
private struct BottleUsed: View {
    let bottle: LoggedCalculation.Bottle
    @State private var label: StockDraft?
    @Environment(ItemKeeper<Stock>.self) private var shelf

    var body: some View {
        if let stock = shelf[bottle.id] {
            Button { label = StockDraft(stock) } label: { name }
                .buttonStyle(.borderless)
                .accessibilityHint(Copy.text("stock.edit.hint"))
                .sheet(item: $label) { StockEditor(draft: $0) }
        } else {
            name
        }
    }

    private var name: some View {
        Label(bottle.name, systemImage: "waterbottle")
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }
}

/// The sessions that used one bottle, for the bottle's own page. It shows nothing if there are none.
struct SessionsUsing: View {
    let bottle: Stock.ID
    @Environment(SessionLog.self) private var log

    var body: some View {
        let sessions = log.all.filter { $0.bottlesUsed.contains { $0.id == bottle } }
        if !sessions.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(Copy.text("stock.usedIn")).font(.headline).accessibilityAddTraits(.isHeader)
                ForEach(sessions) { session in
                    let day = SessionText().moment(session.startedAt)
                    NavigationLink(value: NotebookPage.session(session.id)) {
                        HStack(spacing: 8) {
                            Text((session.title ?? SessionText().done(in: session)).map { "\($0), \(day)" } ?? day)
                                .lineLimit(3)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.forward").imageScale(.small).foregroundStyle(Look.faintInk).accessibilityHidden(true)
                        }
                        .font(.subheadline)
                        .monospacedDigit()
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            // The bottle's page has a stack of its own, which knows nothing of the Notebook.
            .notebookPages()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
