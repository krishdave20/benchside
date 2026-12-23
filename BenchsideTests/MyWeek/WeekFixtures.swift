import Foundation

@testable import Benchside

/// Neutral sessions. None of them is a real experiment.
enum WeekFixtures {
    typealias F = ProtocolFixtures

    static func step(
        _ name: String, _ outcome: RunStep.Outcome = .done(at: F.start), run: UUID = UUID(), notes: String = ""
    ) -> LogEntry.Content {
        let step = ProtocolStep(name: name, notes: notes)
        return .step(StepEvent(run: run, protocolName: "Example", step: RunStep(id: UUID(), step: step, planned: step, outcome: outcome)))
    }

    /// One entry a minute, and an end an hour after the start.
    static func session(_ contents: [LogEntry.Content], start: Date = F.start, ended: Bool = true) throws -> Session {
        var session = Session(startedAt: start)
        for (index, content) in contents.enumerated() {
            try session.add(LogEntry(content, at: start.addingTimeInterval(Double(index + 1) * 60)))
        }
        if ended { try session.end(at: start.addingTimeInterval(3600)) }
        return session
    }

    static func note(_ text: String, _ tags: Set<Note.Tag> = []) -> LogEntry.Content { .note(Note(text, tags: tags)) }

    static func day(_ year: Int, _ month: Int, _ day: Int) throws -> CalendarDay {
        guard let day = CalendarDay(year: year, month: month, day: day) else { throw CalendarDay.NotADay() }
        return day
    }
}
