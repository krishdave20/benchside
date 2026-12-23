/// What the voice needs from `MyWeek`: questions for the PI and brain dumps, word for word.
@MainActor protocol WeekTalking: AnyObject {
    /// "my PI", "my advisor" or a name.
    var mentorName: String { get }
    func addQuestion(_ words: String) -> LogEntry.ID?
    func brainDump(_ words: String) -> LogEntry.ID?
    func openQuestionsWordForWord() -> [String]
}

extension BenchHelper {
    /// Saved at once, since the words are the person's own and "scratch that" takes them back.
    func jot(_ kind: Jot, _ text: String) -> Conversation.Reply? {
        guard let week else { return nil }
        switch kind {
        case .question:
            guard let id = week.addQuestion(text) else { return nil }
            takesBack(note: id)
            return .init(Copy.text("said.question", week.mentorName, text), warning: savingWarning)
        case .dump:
            guard let id = week.brainDump(text) else { return nil }
            takesBack(note: id)
            // Read back in full, a long one would take a minute.
            return .init(Copy.text("said.dump"), warning: savingWarning)
        }
    }

    /// Reads the open ones back and answers none of them.
    func readQuestions() -> Conversation.Reply? {
        guard let week else { return nil }
        let questions = week.openQuestionsWordForWord()
        guard !questions.isEmpty else { return .init(Copy.text("said.questions.none", week.mentorName)) }
        let opening = Copy.text(questions.count == 1 ? "said.questions.one" : "said.questions", week.mentorName, String(questions.count))
        let numbered = questions.enumerated().map { questions.count == 1 ? $1 : "\($0 + 1). \($1)" }
        // A few at a time, so nobody has to remember ten.
        let parts = stride(from: 0, to: numbered.count, by: 3).map { numbered[$0..<min($0 + 3, numbered.count)].joined(separator: "\n") }
        var reply = Conversation.Reply("\(opening)\n\(numbered.joined(separator: "\n"))", spoken: "\(opening)\n\(parts[0])")
        reply.rest = Array(parts.dropFirst())
        return reply
    }
}
