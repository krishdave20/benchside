import SwiftUI

/// The questions for the PI: open ones first, then the answers.
struct QuestionsView: View {
    @State private var writing: WordsRequest?
    @State private var offer: UndoOffer?
    @State private var isMeeting = false
    @State private var isPicking = false
    @Environment(MyWeek.self) private var week
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let open = week.openQuestions
        let answered = week.answeredQuestions
        List {
            WeekNotice()
            if open.isEmpty { WeekEmpty(name: "pi", labware: .clipboard) }
            ForEach(Array(open.enumerated()), id: \.element.id) { index, question in
                row(question).onSheet(row: index, of: open.count)
            }
            VStack(spacing: 12) {
                if !open.isEmpty {
                    Button { isMeeting = true } label: {
                        Label(Copy.text("week.pi.meeting"), systemImage: "person.2").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(InkButtonStyle(isProminent: true))
                }
                Button { write() } label: {
                    Label(Copy.text("week.pi.add"), systemImage: "plus").frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(isProminent: open.isEmpty))
            }
            .onPage()
            if !answered.isEmpty {
                WeekTitle(Copy.text("week.pi.answered"))
                ForEach(Array(answered.enumerated()), id: \.element.id) { index, question in
                    row(question).onSheet(row: index, of: answered.count)
                }
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: open.map(\.id))
        .inkList()
        .undoBar()
        .offersUndo($offer)
        .navigationTitle(Copy.text("week.pi.title", MyWeekText(mentor: week.mentor).mentorName))
        .toolbar { ToolbarItem(placement: .primaryAction) { MentorMenu(isPicking: $isPicking) } }
        .asksForWords($writing)
        .sheet(isPresented: $isPicking) { PickNotesSheet() }
        .fullScreenCover(isPresented: $isMeeting) { MeetingMode() }
    }

    private func write() {
        writing = WordsRequest(title: Copy.text("week.pi.add")) { week.addQuestion($0) }
    }

    private func row(_ question: PIQuestion) -> some View {
        HStack(spacing: 8) {
            TickButton(isDone: question.mark.isDone, label: question.words) { offer = week.tick(question.entry) }
            NavigationLink { QuestionPage(id: question.id) } label: { QuestionLabel(question: question) }
        }
        .swipeActions {
            Button(role: .destructive) { week.log.remove(question.id) } label: {
                Label(Copy.text("entry.delete"), systemImage: "trash")
            }
        }
    }
}

extension MyWeek {
    /// Ticks something off, or opens it again, and says how to take that back.
    func tick(_ entry: LogEntry) -> UndoOffer {
        let old = mark(entry.id)
        setDone(entry.id, !old.isDone)
        return UndoOffer(words: Copy.text(old.isDone ? "week.ticked.open" : "week.ticked.done")) { [self] in restore(old) }
    }
}

struct QuestionLabel: View {
    let question: PIQuestion
    @Environment(MyWeek.self) private var week

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(question.words)
            if let answer = question.mark.answer {
                Label(answer, systemImage: "arrow.turn.down.right").font(.callout.weight(.semibold))
            }
            Text(MyWeekText(mentor: week.mentor).about(question)).font(.footnote).foregroundStyle(Look.faintInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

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

/// More ways to fill the list, and what to call the person who gets it.
private struct MentorMenu: View {
    @Binding var isPicking: Bool
    @State private var isNaming = false
    @State private var name = ""
    @Environment(MyWeek.self) private var week

    var body: some View {
        let text = MyWeekText(mentor: week.mentor)
        Menu {
            Button { isPicking = true } label: { Label(Copy.text("week.pick.title"), systemImage: "pencil") }
            Menu(Copy.text("week.mentor.title", text.mentorName)) {
                ForEach(Mentor.common, id: \.self) { mentor in
                    Toggle(text.name(of: mentor), isOn: Binding(get: { week.mentor == mentor }, set: { _ in week.mentor = mentor }))
                }
                Button(Copy.text("week.mentor.name")) {
                    if case .name(let saved) = week.mentor { name = saved }
                    isNaming = true
                }
            }
        } label: { Label(Copy.text("entry.more"), systemImage: "ellipsis.circle") }
        .alert(Copy.text("week.mentor.name"), isPresented: $isNaming) {
            TextField(Copy.text("week.mentor.name.hint"), text: $name)
            Button(Copy.text("note.save")) { if let name = name.nilIfBlank { week.mentor = .name(name) } }
            Button(Copy.text("entry.cancel"), role: .cancel) {}
        }
    }
}
