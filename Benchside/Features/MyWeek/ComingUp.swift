import SwiftUI

/// Before a session: the next meeting, open questions and open to-dos, each one tap away. Only what
/// there is, so with nothing coming up it takes no room at all.
struct ComingUp: View {
    @Environment(MyWeek.self) private var week
    @Environment(ReminderBook.self) private var reminders
    @State private var isReminding = false

    var body: some View {
        let text = MyWeekText(mentor: week.mentor)
        let (questions, toDos) = (week.openQuestions.count, week.openToDos.count)
        let meeting = week.comingMeetings.first
        if meeting != nil || questions + toDos > 0 || reminders.next != nil {
            VStack(alignment: .leading, spacing: 6) {
                Text(Copy.text("week.coming")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
                if let meeting {
                    row("person.2.wave.2", Copy.text("week.meeting.kind.\(meeting.kind.rawValue)"), detail: text.when(meeting)) {
                        MeetingView(id: meeting.id)
                    }
                }
                if let next = reminders.next {
                    Button { isReminding = true } label: {
                        line("bell", next.item.words, detail: ReminderText().time(next.at, on: .now))
                    }
                    .buttonStyle(.plain)
                }
                if questions > 0 { row("questionmark.bubble", text.waiting(questions: questions)) { QuestionsView() } }
                if toDos > 0 { row("checklist", text.sessions.count("week.coming.toDos", toDos)) { ToDosView() } }
            }
            .sketchCard()
            .sheet(isPresented: $isReminding) { ReminderSheet() }
        }
    }

    private func row(
        _ symbol: String, _ words: String, detail: String? = nil, @ViewBuilder page: @escaping () -> some View
    ) -> some View {
        NavigationLink(destination: page) { line(symbol, words, detail: detail) }
            .buttonStyle(.plain)
    }

    private func line(_ symbol: String, _ words: String, detail: String?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).foregroundStyle(Look.accent).frame(minWidth: 28).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(words).font(.system(.body, design: .rounded, weight: .semibold))
                if let detail { Text(detail).font(.subheadline).foregroundStyle(Look.faintInk) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            Image(systemName: "chevron.forward").imageScale(.small).foregroundStyle(Look.faintInk).accessibilityHidden(true)
        }
        .monospacedDigit()
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }
}

extension MyWeekText {
    /// "3 questions for my PI".
    func waiting(questions count: Int) -> String {
        Copy.text("week.coming.questions.\(count == 1 ? "one" : "other")", String(count), mentorName)
    }
}
