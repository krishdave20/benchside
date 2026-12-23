import SwiftUI

/// The questions for the PI, on a page of their own.
struct QuestionsView: View {
    @State private var offer: UndoOffer?
    @State private var asking = QuestionSheets.Shown()
    @Environment(MyWeek.self) private var week

    var body: some View {
        List {
            WeekNotice()
            if week.openQuestions.isEmpty { WeekEmpty(name: "pi", labware: .clipboard) }
            QuestionRows(offer: $offer, asking: $asking)
        }
        .inkList()
        .undoBar()
        .offersUndo($offer)
        .modifier(QuestionSheets(shown: $asking))
        .navigationTitle(Copy.text("week.pi.title", MyWeekText(mentor: week.mentor).mentorName))
        .toolbar { ToolbarItem(placement: .primaryAction) { MentorMenu(isPicking: $asking.isPicking) } }
    }
}

/// What the list of questions opens. It goes on the list, because on a row it would open once for each.
struct QuestionSheets: ViewModifier {
    struct Shown {
        var writing: WordsRequest?
        var isMeeting = false
        var isPicking = false
    }

    @Binding var shown: Shown
    @Environment(MyWeek.self) private var week
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .animation(reduceMotion ? nil : .snappy, value: week.openQuestions.map(\.id))
            .asksForWords($shown.writing)
            .sheet(isPresented: $shown.isPicking) { PickNotesSheet() }
            .fullScreenCover(isPresented: $shown.isMeeting) { MeetingMode() }
    }
}

/// The open questions, what to do with them, and the way to the answered ones. Rows for any list
/// that has `QuestionSheets`.
struct QuestionRows: View {
    @Binding var offer: UndoOffer?
    @Binding var asking: QuestionSheets.Shown
    @Environment(MyWeek.self) private var week

    var body: some View {
        let open = week.openQuestions
        let answered = week.answeredQuestions.count
        ForEach(Array(open.enumerated()), id: \.element.id) { index, question in
            QuestionRow(question: question, offer: $offer).onSheet(row: index, of: open.count)
        }
        VStack(spacing: 12) {
            if !open.isEmpty {
                Button { asking.isMeeting = true } label: {
                    Label(Copy.text("week.pi.meeting"), systemImage: "person.2").frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
            }
            Button { write() } label: {
                Label(Copy.text("week.pi.add"), systemImage: "plus").frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle())
        }
        .onPage()
        if answered > 0 {
            NavigationLink { AnsweredView() } label: {
                WeekRow(title: Copy.text("week.pi.answered"), symbol: "checkmark.circle", count: answered)
            }
            .onSheet()
        }
    }

    private func write() {
        let list = PasteJob.words({ week.openQuestions.map(\.words) }) { lines in
            for line in lines { week.addQuestion(line) }
            return nil
        }
        asking.writing = WordsRequest(title: Copy.text("week.pi.add"), list: list) { week.addQuestion($0) }
    }
}

/// Questions that are ticked off, with their answers.
private struct AnsweredView: View {
    @State private var offer: UndoOffer?
    @Environment(MyWeek.self) private var week

    var body: some View {
        let answered = week.answeredQuestions
        List {
            if answered.isEmpty { Text(Copy.text("week.pi.answered.none")).foregroundStyle(Look.faintInk).onPage() }
            ForEach(Array(answered.enumerated()), id: \.element.id) { index, question in
                QuestionRow(question: question, offer: $offer).onSheet(row: index, of: answered.count)
            }
        }
        .inkList()
        .undoBar()
        .offersUndo($offer)
        .navigationTitle(Copy.text("week.pi.answered"))
    }
}

private struct QuestionRow: View {
    let question: PIQuestion
    @Binding var offer: UndoOffer?
    @Environment(MyWeek.self) private var week

    var body: some View {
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

/// More ways to fill the list, and what to call the person who gets it.
struct MentorMenu: View {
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
