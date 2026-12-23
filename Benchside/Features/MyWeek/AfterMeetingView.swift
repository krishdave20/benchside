import SwiftUI

/// Afterward: the answers, anything else that was said, and what to do about it.
struct AfterMeetingView: View {
    let id: LabMeeting.ID
    @State private var writing: WordsRequest?
    @Environment(MyWeek.self) private var week

    var body: some View {
        List {
            WeekNotice()
            if let meeting = week.meeting(id) {
                let questions = week.questions(in: meeting)
                WeekTitle(Copy.text("week.after.answers"))
                if questions.isEmpty { Text(Copy.text("week.after.none")).foregroundStyle(Look.faintInk).onPage() }
                ForEach(Array(questions.enumerated()), id: \.element.id) { index, question in
                    row(question).onSheet(row: index, of: questions.count, hasIcon: false)
                }
                WeekTitle(Copy.text("week.after.else"))
                heard(meeting)
            }
        }
        .inkList()
        .navigationTitle(Copy.text("week.after"))
        .navigationBarTitleDisplayMode(.inline)
        .asksForWords($writing)
    }

    private func row(_ question: PIQuestion) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(question.words).font(.headline)
            if let answer = question.mark.answer { Text(answer) }
            Wrap(isCentered: false) {
                Button(Copy.text(question.mark.answer == nil ? "week.pi.answer.write" : "week.pi.answer.edit")) {
                    writing = week.answerRequest(question)
                }
                .buttonStyle(InkButtonStyle())
                if let answer = question.mark.answer { ToDoButton(origin: .init(id: question.id, words: answer), writing: $writing) }
            }
            ToDosMade(from: question.id)
        }
    }

    @ViewBuilder private func heard(_ meeting: LabMeeting) -> some View {
        // Each line can become a to-do of its own.
        let lines = (meeting.heard ?? "").split(whereSeparator: \.isNewline).map(String.init).filter { !$0.isBlank }
        ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
            VStack(alignment: .leading, spacing: 10) {
                Text(line)
                ToDoButton(origin: .init(id: id, words: line), writing: $writing)
            }
            .onSheet(row: index, of: lines.count, hasIcon: false)
        }
        ToDosMade(from: id).onPage()
        Button {
            writing = WordsRequest(title: Copy.text("week.after.else"), words: meeting.heard ?? "", allowsBlank: meeting.heard != nil) { words in
                week.change(id) { $0.heard = words.nilIfBlank }
            }
        } label: {
            Text(Copy.text(meeting.heard == nil ? "week.after.write" : "week.after.edit")).frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle(isProminent: meeting.heard == nil))
        .onPage()
    }
}

/// Opens a page with the words in it, to trim down to something to do.
private struct ToDoButton: View {
    let origin: NoteMark.Origin
    @Binding var writing: WordsRequest?
    @Environment(MyWeek.self) private var week

    var body: some View {
        Button(Copy.text("week.toDo.make")) {
            writing = WordsRequest(title: Copy.text("week.toDo"), words: origin.words) { week.addToDo($0, from: origin) }
        }
        .buttonStyle(InkButtonStyle())
        .accessibilityLabel("\(Copy.text("week.toDo.make")): \(origin.words)")
    }
}

private struct ToDosMade: View {
    let from: UUID
    @Environment(MyWeek.self) private var week

    var body: some View {
        let made = week.toDos(from: from)
        if !made.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(made) { entry in
                    Label(entry.note?.text ?? "", systemImage: "checklist").font(.callout)
                        .accessibilityLabel("\(Copy.text("week.toDo")): \(entry.note?.text ?? "")")
                }
            }
        }
    }
}
