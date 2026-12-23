import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct MeetingAloudTests {
    private final class Clock { var now = Date.distantPast }
    private let clock = Clock()
    private let week: MyWeek
    /// Nine in the morning, on the phone's own clock.
    private let morning: Date

    init() throws {
        morning = try WeekFixtures.day(2026, 1, 12).date().addingTimeInterval(-3 * 3600)
        let clock = clock
        clock.now = morning
        week = MyWeek(
            log: SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { clock.now }),
            marks: FakeItemStore<NoteMark>(), meetings: FakeItemStore<LabMeeting>(), drafts: FakeItemStore<MethodsDraft>(),
            defaults: try #require(UserDefaults(suiteName: "aloud.\(UUID())")), now: { clock.now })
    }

    private func meeting(at minute: Int?) -> LabMeeting {
        var meeting = LabMeeting(day: CalendarDay(morning))
        meeting.minute = minute
        week.put(meeting)
        return meeting
    }

    @Test func itSaysHowManyQuestionsAreOpenOnTheDay() throws {
        var saved = meeting(at: 14 * 60)
        #expect(week.spokenUpdates.isEmpty)
        week.addQuestion("why is the gel smeared?")
        week.addQuestion("which ladder?")
        let update = try #require(week.spokenUpdates.first)
        #expect(week.spokenUpdates.count == 1)
        #expect(update.topic == .reminder)
        #expect(update.text.hasSuffix("2 questions are open."))
        #expect(!update.text.contains("%"))
        #expect(update.isCurrent(at: morning))
        #expect(!update.isCurrent(at: morning.addingTimeInterval(-86400)))
        #expect(!update.isCurrent(at: try #require(saved.start())))
        // Asking again gives the same one, with the count as it is now.
        week.setDone(try #require(week.openQuestions.first?.id), true)
        #expect(week.spokenUpdates.first?.id == update.id)
        #expect(week.spokenUpdates.first?.text.hasSuffix("1 question is open.") == true)
        saved.minute = 15 * 60
        week.put(saved)
        #expect(week.spokenUpdates.first?.id != update.id)
        clock.now = try #require(saved.start()).addingTimeInterval(1)
        #expect(week.spokenUpdates.isEmpty)
    }

    @Test func aMeetingWithoutATimeStaysQuiet() {
        _ = meeting(at: nil)
        week.addQuestion("which ladder?")
        #expect(week.spokenUpdates.isEmpty)
    }

    @Test func theQuestionsComeInOrderAndWordForWord() throws {
        week.addQuestion("why is the gel smeared, at 100 V?")
        clock.now = morning.addingTimeInterval(60)
        week.addQuestion("which ladder?")
        #expect(week.openQuestionsWordForWord() == ["why is the gel smeared, at 100 V?", "which ladder?"])
        week.setDone(try #require(week.openQuestions.first?.id), true)
        #expect(week.openQuestionsWordForWord() == ["which ladder?"])
    }
}
