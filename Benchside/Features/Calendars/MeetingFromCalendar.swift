import SwiftUI

/// In the form for a meeting: take the day and the time from an event. Not there with calendars off.
struct MeetingFromCalendar: View {
    @Binding var meeting: LabMeeting
    @State private var isPicking = false
    @State private var draft: EventDraft?
    @Environment(CalendarBook.self) private var book
    @Environment(MyWeek.self) private var week

    var body: some View {
        if book.isOn {
            VStack(alignment: .leading, spacing: 12) {
                Button { isPicking = true } label: {
                    Label(Copy.text("calendar.pickEvent"), systemImage: "calendar").frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle())
                if meeting.event != nil {
                    Text(Copy.text("calendar.linked")).font(.subheadline).foregroundStyle(Look.faintInk)
                    Button(Copy.text("calendar.unlink")) { meeting.event = nil }.frame(minHeight: 44)
                } else if week.meeting(meeting.id) != nil {
                    Button { draft = EventDraft(meeting) } label: {
                        Label(Copy.text("calendar.add"), systemImage: "calendar.badge.plus").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(InkButtonStyle())
                }
            }
            .sheet(isPresented: $isPicking) { EventPicker { meeting.take($0) } }
            .addsToCalendar($draft)
        }
    }
}

/// On the page of a meeting: says if its event moved or is gone. The person decides what happens.
struct MeetingCalendarCard: View {
    let meeting: LabMeeting
    @Environment(CalendarBook.self) private var book

    var body: some View {
        switch book.standing(of: meeting) {
        case .moved(let event):
            VStack(alignment: .leading, spacing: 12) {
                Text(Copy.text("calendar.moved", when(event))).font(.headline).monospacedDigit()
                Button { book.takeNewTime(event, for: meeting.id) } label: {
                    Text(Copy.text("calendar.moved.take")).frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
                Button { book.keepOldTime(event, for: meeting.id) } label: {
                    Text(Copy.text("calendar.moved.keep")).frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle())
            }
            .sketchCard()
        case .gone:
            VStack(alignment: .leading, spacing: 12) {
                Text(Copy.text("calendar.gone"))
                Button(Copy.text("calendar.gone.ok")) { book.unlink(meeting.id) }.buttonStyle(InkButtonStyle())
            }
            .sketchCard()
        case .same, nil: EmptyView()
        }
    }

    /// Written the same way as the time of the meeting, to compare the two.
    private func when(_ event: CalendarEvent) -> String {
        var moved = meeting
        moved.take(event)
        return MyWeekText().when(moved)
    }
}

/// In the list of meetings, so a new time is not missed.
struct MeetingMovedLine: View {
    let meeting: LabMeeting
    @Environment(CalendarBook.self) private var book

    var body: some View {
        if case .moved = book.standing(of: meeting) {
            Label(Copy.text("calendar.moved.line"), systemImage: "calendar").font(.subheadline)
        }
    }
}
