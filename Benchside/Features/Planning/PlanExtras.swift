import SwiftUI

/// At the end of the plan: things that go with the day whether or not anything is planned.
struct PlanExtras: View {
    @Environment(LeavingBook.self) private var leaving
    @Environment(ThawBook.self) private var thaw
    @State private var isLeaving = false
    @State private var isThawing = false
    @Environment(ReminderBook.self) private var reminders
    @State private var isReminding = false

    var body: some View {
        let count = leaving.list.items.count
        PlanLink(title: Copy.text("remind.title"), detail: ReminderText().status(reminders)) { isReminding = true }
            .sheet(isPresented: $isReminding) { ReminderSheet() }
        PlanLink(
            title: Copy.text("leave.title"),
            detail: count == 0 ? Copy.text("leave.count.none") : ProtocolText().counted("leave.count", count)
        ) { isLeaving = true }
            .sheet(isPresented: $isLeaving) { LeavingEditor() }
        PlanLink(title: Copy.text("thaw.title"), detail: ThawReminderText().status(thaw)) { isThawing = true }
            .sheet(isPresented: $isThawing) { ThawSheet() }
    }
}

/// A card that opens a sheet.
struct PlanLink: View {
    let title: String
    let detail: String
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Look.title(.headline))
                    Text(detail).font(.subheadline).foregroundStyle(Look.faintInk)
                }
                Spacer(minLength: 12)
                Image(systemName: "chevron.forward").foregroundStyle(Look.faintInk).accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sketchCard()
    }
}
