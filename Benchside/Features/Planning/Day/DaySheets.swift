import SwiftUI

/// What a tap in the day can open.
enum DaySheet: Identifiable, Hashable {
    case options, pick, thaw, reminders, tomorrow
    case edit(UUID), time(UUID, ProtocolStep), meeting(String), prep([String])

    var id: Self { self }
}

struct DaySheetView: View {
    let sheet: DaySheet
    @Binding var offer: UndoOffer?

    var body: some View {
        switch sheet {
        case .options: DayOptions()
        case .pick: PlanPicker()
        case .thaw: ThawSheet()
        case .reminders: ReminderSheet()
        case .tomorrow: TomorrowSheet()
        case .edit(let id): DayEditSheet(id: id, offer: $offer)
        case .time(let id, let step): StepTimesView(id: id, only: step.id)
        case .meeting(let id): MeetingSheet(id: id)
        case .prep(let ids): PrepSheet(ids: ids)
        }
    }
}

/// What was put off until tomorrow, to look over or bring back.
private struct TomorrowSheet: View {
    @Environment(DayBook.self) private var book

    var body: some View {
        PlanSheet(title: Copy.text("day.tomorrow")) {
            if book.namesTomorrow.isEmpty { Text(Copy.text("day.tomorrow.none")).foregroundStyle(Look.faintInk) }
            ForEach(book.idsTomorrow, id: \.self) { id in
                VStack(alignment: .leading, spacing: 10) {
                    Text(book.name(id) ?? "").font(Look.title(.headline))
                    Button { _ = book.bringBack(id) } label: { Text(Copy.text("day.today")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle())
                }
                .sketchCard()
            }
        }
    }
}

/// One meeting. The plan goes around it unless somebody says not to.
private struct MeetingSheet: View {
    let id: String
    @Environment(DayBook.self) private var book
    @Environment(CalendarBook.self) private var calendar

    var body: some View {
        let day = book.day(at: .now)
        PlanSheet(title: Copy.text("calendar.plan.title")) {
            if let meeting = day.meetings.first(where: { $0.id == id }) { MeetingToggle(meeting: meeting, day: day) }
            Text(Copy.text("calendar.plan.detail")).font(.footnote).foregroundStyle(Look.faintInk)
        }
    }
}

struct MeetingToggle: View {
    let meeting: PlanMeeting
    let day: DayBook.Day
    @Environment(CalendarBook.self) private var calendar
    private let text = PlanText()

    var body: some View {
        Button { calendar.setLeftOut(meeting, !meeting.isLeftOut) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Image(systemName: meeting.isLeftOut ? "circle" : "checkmark.circle.fill")
                    .font(.title2).foregroundStyle(Look.accent).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.text("plan.row.range", text.time(meeting.start, on: day.start), text.time(meeting.end, on: day.start)))
                        .font(Look.number(.headline)).monospacedDigit()
                    Text(meeting.title.nilIfBlank ?? Copy.text("calendar.untitled"))
                        .foregroundStyle(meeting.isLeftOut ? Look.faintInk : Look.ink)
                }
                .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Copy.text(meeting.isLeftOut ? "calendar.plan.out" : "calendar.plan.in"))
        .accessibilityHint(Copy.text(meeting.isLeftOut ? "calendar.plan.putBack" : "calendar.plan.leaveOut"))
        .buzzes(.selection, trigger: meeting.isLeftOut)
    }
}
