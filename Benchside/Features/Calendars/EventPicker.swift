import SwiftUI

/// The events of the next weeks, to make one of them a lab meeting.
struct EventPicker: View {
    let pick: (CalendarEvent) -> Void
    @Environment(CalendarBook.self) private var book
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let choices = book.choices
        let suggestions = book.suggestions
        NavigationStack {
            List {
                if book.isBlocked {
                    CalendarBlocked().onPage()
                } else if book.access == .full, choices.isEmpty {
                    Text(Copy.text(book.ticked.isEmpty ? "calendar.choose.noTicks" : "calendar.choose.empty")).onPage()
                }
                if !suggestions.isEmpty {
                    WeekTitle(Copy.text("calendar.choose.maybe"))
                    rows(suggestions, showsDay: true)
                }
                // Already in order, so the days are too.
                ForEach(Self.days(choices), id: \.day) { day in
                    WeekTitle(Self.name(day.day.date()))
                    rows(day.events, showsDay: false)
                }
            }
            .inkList()
            .navigationTitle(Copy.text("calendar.choose"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("entry.cancel")) { dismiss() } }
            }
        }
        .tint(Look.accent)
        .task { await book.refresh() }
    }

    private static func days(_ events: [CalendarEvent]) -> [(day: CalendarDay, events: [CalendarEvent])] {
        events.reduce(into: []) { days, event in
            let day = CalendarDay(event.start)
            if days.last?.day == day { days[days.count - 1].events.append(event) } else { days.append((day, [event])) }
        }
    }

    private static func name(_ date: Date) -> String { date.formatted(.dateTime.weekday(.wide).day().month(.wide)) }

    private func rows(_ events: [CalendarEvent], showsDay: Bool) -> some View {
        ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
            Button {
                pick(event)
                dismiss()
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(event.title.nilIfBlank ?? Copy.text("calendar.untitled")).font(.system(.headline, design: .serif))
                    Text(when(event, showsDay)).font(.subheadline).monospacedDigit().foregroundStyle(Look.faintInk)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onSheet(row: index, of: events.count, hasIcon: false)
        }
    }

    private func when(_ event: CalendarEvent, _ showsDay: Bool) -> String {
        let text = PlanText()
        let time = Copy.text("plan.row.range", text.time(event.start, on: event.start), text.time(event.end, on: event.start))
        return showsDay ? "\(Self.name(event.start)), \(time)" : time
    }
}
