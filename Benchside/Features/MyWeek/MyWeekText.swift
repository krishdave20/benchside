import Foundation

/// Words for meetings, questions, to-dos and the rest of `MyWeek`.
struct MyWeekText {
    var mentor = Mentor.pi
    var sessions = SessionText()

    /// "my PI", or the name.
    var mentorName: String { name(of: mentor) }

    func name(of mentor: Mentor) -> String {
        switch mentor {
        case .pi: Copy.text("week.mentor.pi")
        case .advisor: Copy.text("week.mentor.advisor")
        case .mentor: Copy.text("week.mentor.mentor")
        case .name(let name): name
        }
    }

    func name(_ session: Session) -> String { session.title ?? sessions.moment(session.startedAt) }

    /// What a question was about, as far as the record knows: the session and the last thing done.
    func about(_ question: PIQuestion) -> String {
        guard let session = question.session else { return sessions.moment(question.entry.at) }
        let place = Copy.text("week.pi.during", name(session))
        guard let before = question.justBefore else { return place }
        return "\(place) \(Copy.text("week.pi.after", sessions.title(before.content)))"
    }
}
