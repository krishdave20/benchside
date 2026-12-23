import SwiftUI

/// The Lab meeting divider: the next meeting and the questions to bring. Everything else is behind one row.
/// It is a page of the Notebook, so it has no title or `NavigationStack` of its own.
struct MeetingsView: View {
    @State private var draft: LabMeeting?
    @State private var offer: UndoOffer?
    @State private var asking = QuestionSheets.Shown()
    @Environment(MyWeek.self) private var week

    var body: some View {
        List {
            WeekNotice()
            if let next = week.comingMeetings.first {
                SheetTitle("week.meetings.next", isFirst: true)
                MeetingRows(meetings: [next], offer: $offer)
            } else {
                WeekEmpty(name: "meetings", labware: .flask)
                // Later on, the plus at the top of the Notebook is enough.
                Button { draft = LabMeeting(day: CalendarDay(week.now())) } label: {
                    Label(Copy.text("week.meeting.new"), systemImage: "plus").frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
                .onPage()
            }
            HStack {
                Text(Copy.text("week.pi.title", MyWeekText(mentor: week.mentor).mentorName))
                    .font(Look.title(.title2))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                MentorMenu(isPicking: $asking.isPicking)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .onPage(.title)
            if week.openQuestions.isEmpty {
                Text(Copy.text("week.pi.none")).foregroundStyle(Look.faintInk).onPage()
            }
            QuestionRows(offer: $offer, asking: $asking)
            NavigationLink { OtherMeetingsView() } label: { WeekRow(title: Copy.text("week.meetings.rest"), symbol: "tray.full") }.onSheet()
        }
        .inkList(drawsPaper: false)
        .offersUndo($offer)
        .modifier(QuestionSheets(shown: $asking))
        .sheet(item: $draft) { MeetingEditor(meeting: $0) }
    }
}

/// The recap, the meetings after the next one, and the ones that are over.
private struct OtherMeetingsView: View {
    @State private var offer: UndoOffer?
    @Environment(MyWeek.self) private var week

    var body: some View {
        let later = Array(week.comingMeetings.dropFirst())
        let past = week.pastMeetings
        List {
            NavigationLink { RecapView() } label: { WeekRow(title: Copy.text("recap.title"), symbol: "doc.text") }.onSheet()
            if !later.isEmpty {
                WeekTitle(Copy.text("week.meetings.later"))
                MeetingRows(meetings: later, offer: $offer)
            }
            if !past.isEmpty {
                WeekTitle(Copy.text("week.meetings.past"))
                MeetingRows(meetings: past, offer: $offer)
            }
        }
        .inkList()
        .offersUndo($offer)
        .navigationTitle(Copy.text("week.meetings.rest"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct MeetingRows: View {
    let meetings: [LabMeeting]
    @Binding var offer: UndoOffer?
    @Environment(MyWeek.self) private var week

    var body: some View {
        ForEach(Array(meetings.enumerated()), id: \.element.id) { index, meeting in
            NavigationLink { MeetingView(id: meeting.id) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Copy.text("week.meeting.kind.\(meeting.kind.rawValue)")).font(.system(.headline, design: .serif))
                    Text(MyWeekText().when(meeting)).font(.subheadline).foregroundStyle(Look.faintInk)
                    MeetingMovedLine(meeting: meeting)
                }
                .frame(minHeight: 44)
            }
            .onSheet(row: index, of: meetings.count, hasIcon: false)
            .swipeActions {
                Button(role: .destructive) { offer = week.removeMeeting(meeting) } label: {
                    Label(Copy.text("entry.delete"), systemImage: "trash")
                }
            }
        }
    }
}

/// When it is and what kind. Everything but the day and the kind can be left alone.
struct MeetingEditor: View {
    @State var meeting: LabMeeting
    @Environment(MyWeek.self) private var week
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    MeetingFromCalendar(meeting: $meeting)
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(LabMeeting.Kind.allCases, id: \.self, content: kindButton)
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        DatePicker(Copy.text("week.meeting.day"), selection: day(\.day), displayedComponents: .date)
                            .frame(minHeight: 44)
                        Toggle(Copy.text("week.meeting.hasTime"), isOn: hasTime).frame(minHeight: 44)
                        if meeting.minute != nil {
                            DatePicker(Copy.text("week.meeting.time"), selection: time, displayedComponents: .hourAndMinute)
                                .frame(minHeight: 44)
                        }
                        Toggle(Copy.text("week.meeting.hasTarget"), isOn: hasTarget).frame(minHeight: 44)
                        if let minutes = meeting.targetMinutes {
                            Stepper(value: Binding(get: { minutes }, set: { meeting.targetMinutes = $0 }), in: 1...180) {
                                Text(Copy.text("week.meeting.target", String(minutes))).monospacedDigit()
                            }
                            .frame(minHeight: 44)
                        }
                        Toggle(Copy.text("week.meeting.hasSince"), isOn: hasSince).frame(minHeight: 44)
                        if meeting.since != nil {
                            DatePicker(Copy.text("week.meeting.since"), selection: since, in: ...week.now(), displayedComponents: .date)
                                .frame(minHeight: 44)
                        }
                    }
                    .sketchCard()
                    Button {
                        week.put(meeting)
                        dismiss()
                    } label: { Text(Copy.text("note.save")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                }
                .padding(20)
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text(week.meeting(meeting.id) == nil ? "week.meeting.new" : "week.meeting.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("entry.cancel")) { dismiss() } }
            }
        }
        .tint(Look.accent)
    }

    private func kindButton(_ kind: LabMeeting.Kind) -> some View {
        let isOn = meeting.kind == kind
        return Button { meeting.kind = kind } label: {
            Label(Copy.text("week.meeting.kind.\(kind.rawValue)"), systemImage: isOn ? "checkmark.circle.fill" : "circle")
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(InkButtonStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: Between the saved values and the pickers

    private func day(_ path: WritableKeyPath<LabMeeting, CalendarDay>) -> Binding<Date> {
        Binding { meeting[keyPath: path].date() } set: { meeting[keyPath: path] = CalendarDay($0) }
    }

    private var time: Binding<Date> {
        Binding { meeting.start() ?? week.now() } set: { meeting.setTime($0) }
    }

    /// The time starts at the current one, which is only a place for the picker to begin.
    private var hasTime: Binding<Bool> {
        Binding { meeting.minute != nil } set: { meeting.setTime($0 ? week.now() : nil) }
    }

    private var hasTarget: Binding<Bool> {
        Binding { meeting.targetMinutes != nil } set: { meeting.targetMinutes = $0 ? 10 : nil }
    }

    private var since: Binding<Date> {
        Binding { week.gatheringStart(of: meeting) } set: { meeting.since = CalendarDay($0) }
    }

    private var hasSince: Binding<Bool> {
        Binding { meeting.since != nil } set: { isOn in
            meeting.since = isOn ? CalendarDay(week.gatheringStart(of: meeting)) : nil
        }
    }
}
