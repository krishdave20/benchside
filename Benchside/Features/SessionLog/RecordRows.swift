import SwiftUI

/// Sessions, and protocols followed without one, on one sheet in the order they happened.
struct RecordRows: View {
    let pages: [RecordPage]
    @Binding var offer: UndoOffer?

    var body: some View {
        ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
            Group {
                switch page {
                case .session(let session): SessionRow(session: session)
                case .run(let item): RunRow(item: item, offer: $offer)
                }
            }
            .onSheet(row: index, of: pages.count, hasIcon: false)
        }
    }
}

/// A protocol followed without a session. It looks like a session, because it is found the same way.
struct RunRow: View {
    let item: FollowedRun
    @Binding var offer: UndoOffer?
    @Environment(ProtocolDesk.self) private var desk

    var body: some View {
        NavigationLink(value: NotebookPage.run(item.id)) {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name).font(.system(.headline, design: .serif))
                Text(SessionText().moment(item.run.startedAt)).font(.subheadline)
                Text(RunText().state(item.run)).font(.subheadline).foregroundStyle(Look.faintInk)
            }
            .monospacedDigit()
            .padding(.vertical, 4)
        }
        .swipeActions {
            // One under way is finished or closed on its own page first.
            if item.run.isEnded {
                Button(role: .destructive) { offer = desk.delete(item, isInSession: false) } label: {
                    Label(Copy.text("past.delete"), systemImage: "trash")
                }
            }
        }
    }
}

extension RunText {
    /// "5 of 6 steps done", or "Under way. Step 2 of 6".
    func state(_ run: ProtocolRun) -> String {
        run.isEnded ? tally(run.tally).joined(separator: ", ") : "\(Copy.text("protocol.run.underWay")). \(place(run))"
    }
}

extension ProtocolDesk {
    /// Steps and notes written into a session stay there, and the words say so.
    func delete(_ item: FollowedRun, isInSession: Bool) -> UndoOffer {
        remove(item.id)
        return UndoOffer(words: Copy.text(isInSession ? "past.deleted" : "past.deleted.own")) { [self] in restore(item) }
    }
}
