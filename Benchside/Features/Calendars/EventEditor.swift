import EventKit
import EventKitUI
import SwiftUI

/// What Apple's event editor starts with. The person changes it, picks the calendar and adds it.
struct EventDraft: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let start: Date
    let end: Date
    var isAllDay = false

    /// An hour long, because a meeting in the app has no end. Without a time it is for the whole day.
    init(_ meeting: LabMeeting) {
        title = Copy.text("week.meeting.kind.\(meeting.kind.rawValue)")
        let time = meeting.start()
        start = time ?? meeting.day.date()
        end = start.addingTimeInterval(3600)
        isAllDay = time == nil
    }

    /// Nil if the protocol has no time in the plan.
    init?(_ row: DayBook.Row, in day: DayBook.Day) {
        guard let first = row.placed.first, let last = row.placed.last, last.end > first.start else { return nil }
        title = row.name
        start = day.date(first.start)
        end = day.date(last.end)
    }
}

extension View {
    func addsToCalendar(_ draft: Binding<EventDraft?>) -> some View {
        sheet(item: draft) { EventEditor(draft: $0).ignoresSafeArea() }
    }
}

/// Apple's own sheet for a new event. It runs outside the app and saves the event itself, so it
/// needs no permission. The app never writes to a calendar, and is not told what was saved.
private struct EventEditor: UIViewControllerRepresentable {
    let draft: EventDraft
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let store = EKEventStore()
        let event = EKEvent(eventStore: store)
        event.title = draft.title
        event.startDate = draft.start
        event.endDate = draft.end
        event.isAllDay = draft.isAllDay
        let editor = EKEventEditViewController()
        editor.eventStore = store
        editor.event = event
        editor.editViewDelegate = context.coordinator
        return editor
    }

    func updateUIViewController(_ editor: EKEventEditViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator { dismiss() } }

    final class Coordinator: NSObject, @preconcurrency EKEventEditViewDelegate {
        private let close: @MainActor () -> Void
        init(close: @escaping @MainActor () -> Void) { self.close = close }

        @MainActor func eventEditViewController(
            _ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction
        ) { close() }
    }
}
