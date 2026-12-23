import SwiftUI

/// One question, what it was about, and the answer.
struct QuestionPage: View {
    let id: LogEntry.ID
    @State private var writing: WordsRequest?
    @State private var offer: UndoOffer?
    @State private var isEditing = false
    @Environment(MyWeek.self) private var week
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            if let question = week.question(id) {
                Text(question.words).font(Look.title(.title2)).textSelection(.enabled).onPage()
                if let session = question.session {
                    NavigationLink(value: NotebookPage.session(session.id)) { about(question) }.onSheet()
                } else {
                    about(question).onSheet()
                }
                if let answer = question.mark.answer {
                    WeekTitle(Copy.text("week.pi.answer"))
                    Text(answer).textSelection(.enabled).onSheet()
                }
                buttons(question).onPage()
            }
        }
        .inkList()
        .offersUndo($offer)
        .navigationTitle(Copy.text("week.pi.one"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .primaryAction) { menu } }
        .asksForWords($writing)
        .sheet(isPresented: $isEditing) { NoteSheet(editing: week.log.entry(id)) }
    }

    private func about(_ question: PIQuestion) -> some View {
        Label(MyWeekText(mentor: week.mentor).about(question), systemImage: "book.closed").frame(minHeight: 44)
    }

    private func buttons(_ question: PIQuestion) -> some View {
        VStack(spacing: 12) {
            Button { writing = week.answerRequest(question) } label: {
                Text(Copy.text(question.mark.answer == nil ? "week.pi.answer.write" : "week.pi.answer.edit"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
            Button { offer = week.tick(question.entry) } label: {
                Text(Copy.text(question.mark.isDone ? "week.pi.reopen" : "week.pi.tick")).frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle())
        }
    }

    private var menu: some View {
        Menu {
            Button { isEditing = true } label: { Label(Copy.text("note.edit"), systemImage: "pencil") }
            Button {
                week.setQuestion(id, false)
                dismiss()
            } label: { Label(Copy.text("week.pi.untag"), systemImage: "tag.slash") }
            Button(role: .destructive) {
                week.log.remove(id)
                // The page before this one offers Undo.
                dismiss()
            } label: { Label(Copy.text("entry.delete"), systemImage: "trash") }
        } label: { Label(Copy.text("entry.more"), systemImage: "ellipsis.circle") }
    }
}

extension MyWeek {
    func answerRequest(_ question: PIQuestion) -> WordsRequest {
        WordsRequest(
            title: Copy.text("week.pi.answer"), about: question.words, words: question.mark.answer ?? "",
            allowsBlank: question.mark.answer != nil
        ) { [self] in answer(question.id, $0) }
    }
}

/// Turns a note that is already there into a question.
struct AskPIButton: View {
    let entry: LogEntry
    @Environment(MyWeek.self) private var week

    var body: some View {
        if let note = entry.note {
            let isQuestion = note.tags.contains(.question)
            Button { week.setQuestion(entry.id, !isQuestion) } label: {
                Label(
                    isQuestion
                        ? Copy.text("week.pi.untag") : Copy.text("week.pi.ask", MyWeekText(mentor: week.mentor).mentorName),
                    systemImage: isQuestion ? "tag.slash" : "questionmark.bubble")
            }
        }
    }
}

/// The notes, each with one button that makes it a question.
struct PickNotesSheet: View {
    @Environment(MyWeek.self) private var week
    @Environment(\.dismiss) private var dismiss
    /// The ones here when the page opened, so a tap does not make a row jump away.
    @State private var ids: [LogEntry.ID] = []

    var body: some View {
        NavigationStack {
            List {
                if ids.isEmpty { Text(Copy.text("week.pick.none")).foregroundStyle(Look.faintInk).onPage() }
                ForEach(Array(ids.compactMap(week.log.entry).enumerated()), id: \.element.id) { index, entry in
                    let isQuestion = entry.note?.tags.contains(.question) == true
                    Button { week.setQuestion(entry.id, !isQuestion) } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(entry.note?.text ?? "").multilineTextAlignment(.leading)
                                Text(SessionText().moment(entry.at)).font(.footnote).foregroundStyle(Look.faintInk)
                            }
                            Spacer()
                            Image(systemName: isQuestion ? "checkmark.circle.fill" : "circle")
                                .font(.title2)
                                .foregroundStyle(Look.accent)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isQuestion ? .isSelected : [])
                    .onSheet(row: index, of: ids.count)
                }
            }
            .inkList()
            .navigationTitle(Copy.text("week.pick.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(Copy.text("week.pick.done")) { dismiss() } } }
        }
        .tint(Look.accent)
        .onAppear { ids = week.plainNotes.map(\.id) }
    }
}
