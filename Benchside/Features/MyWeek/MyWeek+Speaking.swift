import Foundation

/// What there is to say about meetings and questions. One place elsewhere decides whether it is said.
extension MyWeek: SpokenUpdateSource {
    /// One line for each meeting with a time, on its day and until it starts. None if there is
    /// nothing to ask.
    var spokenUpdates: [SpokenUpdate] {
        let open = openQuestions.count
        guard open > 0 else { return [] }
        return comingMeetings.compactMap { meeting in
            guard let start = meeting.start(), start > now() else { return nil }
            let time = start.formatted(date: .omitted, time: .shortened)
            let kind = Copy.text("week.meeting.kind.\(meeting.kind.rawValue)")
            return SpokenUpdate(
                // A meeting that was moved is a new thing to say.
                id: "meeting.\(meeting.id).\(Int(start.timeIntervalSinceReferenceDate))", topic: .reminder,
                due: Calendar.current.startOfDay(for: start), expires: start,
                text: Copy.text("week.said.meeting.\(open == 1 ? "one" : "other")", kind, time, String(open)))
        }
    }

    /// The open questions in the order of the list, word for word, for reading out one by one.
    func openQuestionsWordForWord() -> [String] { openQuestions.map(\.words) }
}

extension MyWeek: WeekTalking {
    var mentorName: String { MyWeekText(mentor: mentor).mentorName }
    @discardableResult func addQuestion(_ words: String) -> LogEntry.ID? { addQuestion(words, during: nil) }
}
