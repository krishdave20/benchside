import Testing

@testable import Benchside

/// A name with no text would show up on screen as its raw key.
@MainActor @Suite struct NotebookWordsTests {
    @Test func everyDividerOrderAndKindHasAName() {
        var keys = NotebookDivider.allCases.map { "divider.\($0.rawValue)" }
        keys += NotesView.Order.allCases.map { "notebook.order.\($0.rawValue)" }
        keys += SessionsPage.Order.allCases.map { "notebook.order.\($0.rawValue)" }
        keys += NoteKind.allCases.map(\.title)
        keys += KeptThing.Kind.allCases.map { "notebook.found.\($0.rawValue)" }
        keys += ["questions", "toDos"].flatMap { ["week.coming.\($0).one", "week.coming.\($0).other"] }
        for key in keys { #expect(Copy.lookup(key) != nil, "\(key)") }
    }

    @Test func countsReadAsWords() {
        let text = SessionText()
        #expect(text.contents(2, notes: 1) == "2 sessions, 1 note")
        #expect(text.contents(0, notes: 3) == "3 notes")
        #expect(text.contents(0, notes: 0) == "0 sessions")
        #expect(MyWeekText().waiting(questions: 1) == "1 question for my PI")
        #expect(MyWeekText(mentor: .advisor).waiting(questions: 3) == "3 questions for my advisor")
    }
}
