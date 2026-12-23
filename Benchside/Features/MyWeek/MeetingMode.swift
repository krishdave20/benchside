import SwiftUI

/// The open questions one at a time, for reading out in a meeting.
struct MeetingMode: View {
    /// Set when it opens. Ticking one off must not move the next one under a finger.
    @State private var ids: [LogEntry.ID] = []
    @State private var index = 0
    @State private var writing: WordsRequest?
    @Environment(MyWeek.self) private var week

    var body: some View {
        OneAtATime(title: Copy.text("week.pi.meeting"), count: ids.count, index: $index) { index in
            if let question = week.question(ids[index]) {
                VStack(alignment: .leading, spacing: 18) {
                    Text(question.words).font(Look.title(.largeTitle))
                    Text(MyWeekText(mentor: week.mentor).about(question)).font(.title3).foregroundStyle(Look.faintInk)
                    if let answer = question.mark.answer {
                        Label(answer, systemImage: "arrow.turn.down.right").font(.title3.weight(.semibold))
                    }
                }
            }
        } extra: { index in
            if let question = week.question(ids[index]) { buttons(question) }
        }
        .asksForWords($writing)
        .onAppear { if ids.isEmpty { ids = week.openQuestions.map(\.id) } }
    }

    private func buttons(_ question: PIQuestion) -> some View {
        Wrap {
            Button { week.setDone(question.id, !question.mark.isDone) } label: {
                Label(
                    Copy.text(question.mark.isDone ? "week.pi.asked" : "week.pi.tick"),
                    systemImage: question.mark.isDone ? "checkmark.circle.fill" : "circle")
            }
            .buttonStyle(InkButtonStyle())
            .accessibilityAddTraits(question.mark.isDone ? .isSelected : [])
            Button(Copy.text(question.mark.answer == nil ? "week.pi.answer.write" : "week.pi.answer.edit")) {
                writing = week.answerRequest(question)
            }
            .buttonStyle(InkButtonStyle())
        }
    }
}
