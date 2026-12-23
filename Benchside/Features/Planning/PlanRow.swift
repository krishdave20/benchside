import SwiftUI

/// One protocol in the plan: when, and what can be done with it.
struct PlanRow: View {
    let row: DayBook.Row
    let day: DayBook.Day
    let start: () -> Void
    let setTimes: () -> Void
    let move: () -> Void
    @Environment(DayBook.self) private var book
    @Environment(CalendarBook.self) private var calendar
    @State private var draft: EventDraft?
    private let text = PlanText()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.name).font(Look.title(.title3))
                    when
                }
                Spacer(minLength: 8)
                options
            }
            if row.state != .done, !row.missing.isEmpty {
                Label(ProtocolText().counted("plan.missing", row.missing.count), systemImage: "questionmark.circle").font(.headline)
                Text(Copy.text("plan.missing.body")).foregroundStyle(Look.faintInk)
                Button(action: setTimes) { Text(Copy.text("plan.times")).frame(maxWidth: .infinity) }
                    .buttonStyle(InkButtonStyle(isProminent: true))
            }
            if row.state != .done {
                Button(action: start) {
                    Label(Copy.text(row.state == .waiting ? "plan.row.start" : "plan.row.resume"), systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle())
            }
        }
        .sketchCard()
        .addsToCalendar($draft)
    }

    @ViewBuilder private var when: some View {
        if row.state == .done { Label(Copy.text("plan.row.done"), systemImage: "checkmark.circle.fill") }
        if case .underWay = row.state { Label(Copy.text("plan.row.running"), systemImage: "arrow.right.circle") }
        if let first = row.placed.first, let last = row.placed.last {
            Text(text.range(first.start, last.end, in: day)).font(Look.number(.headline)).monospacedDigit()
        }
        if let date = row.notBefore {
            Text(Copy.text("plan.row.moved", text.time(date, on: day.start))).font(.subheadline).foregroundStyle(Look.faintInk)
        }
    }

    private var options: some View {
        let place = book.plan.items.firstIndex { $0.id == row.id } ?? 0
        return Menu {
            if row.state != .done {
                Button(Copy.text("plan.row.times"), systemImage: "clock", action: setTimes)
            }
            if row.state == .waiting {
                Button(Copy.text("plan.row.move"), systemImage: "arrow.left.and.right", action: move)
                Button(Copy.text("plan.row.up"), systemImage: "arrow.up") { book.change { $0.shift(row.id, by: -1) } }
                    .disabled(place == 0)
                Button(Copy.text("plan.row.down"), systemImage: "arrow.down") { book.change { $0.shift(row.id, by: 1) } }
                    .disabled(place == book.plan.items.count - 1)
            }
            if calendar.isOn, let event = EventDraft(row, in: day) {
                Button(Copy.text("calendar.add"), systemImage: "calendar.badge.plus") { draft = event }
            }
            // Only the plan forgets it. The protocol, and a run under way, stay.
            Button(Copy.text("plan.row.remove"), systemImage: "minus.circle") { book.change { $0.toggle(row.id) } }
        } label: {
            Image(systemName: "ellipsis").font(.headline).foregroundStyle(Look.accent)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Copy.text("plan.row.options", row.name))
    }
}
