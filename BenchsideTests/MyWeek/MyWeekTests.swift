import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct MyWeekTests {
    private typealias F = TimerFixtures
    private final class Clock { var now = TimerFixtures.start }

    private let clock = Clock()
    private let sessions = FakeItemStore<Session>()
    private let notes = FakeItemStore<LogEntry>()
    private let marks = FakeItemStore<NoteMark>()
    private let meetings = FakeItemStore<LabMeeting>()
    private let drafts = FakeItemStore<MethodsDraft>()
    private let defaults: UserDefaults

    init() throws { defaults = try #require(UserDefaults(suiteName: "week.\(UUID())")) }

    private func open() -> MyWeek {
        let clock = clock
        return MyWeek(
            log: SessionLog(sessions: sessions, notes: notes, now: { clock.now }), marks: marks,
            meetings: meetings, drafts: drafts, defaults: defaults, now: { clock.now })
    }

    @Test func aQuestionKeepsTheExactWordsAndWhatItWasAbout() throws {
        let week = open()
        week.log.start()
        week.log.add(.reading(LoggedValue("annealing temperature", .temperature(Temperature(58, .celsius)))))
        week.log.addNote("lane 3 looks odd")
        let id = try #require(week.addQuestion("why is the gel smeared, at 100 V?"))
        let question = try #require(week.openQuestions.first)
        #expect(question.id == id)
        #expect(question.words == "why is the gel smeared, at 100 V?")
        #expect(question.session?.id == week.log.current?.id)
        // A note is not something that was done.
        #expect(question.justBefore?.values.first?.label == "annealing temperature")
    }

    @Test func aQuestionCanBeAboutAPastSession() throws {
        let week = open()
        week.log.start()
        let past = try #require(week.log.end())
        week.log.start()
        let id = try #require(week.addQuestion("which ladder?", during: past.id))
        #expect(week.question(id)?.session?.id == past.id)
        #expect(week.log.current?.entries.isEmpty == true)
    }

    @Test func withoutASessionItStandsOnItsOwn() throws {
        let week = open()
        #expect(week.addQuestion("   ") == nil)
        let id = try #require(week.addQuestion("can I go to the conference?"))
        #expect(week.question(id)?.session == nil)
        #expect(notes.saved.map(\.id) == [id])
    }

    @Test func aNewMeetingStartsFromTheWeekAndCanBeEmptiedAgain() throws {
        let week = open()
        let meeting = LabMeeting(day: CalendarDay(clock.now))
        week.put(meeting)
        #expect(week.startFromWeek(meeting.id, runs: []) == nil, "nothing to start from")
        week.log.addNote("lane 3 looks odd")
        week.addToDo("run it again")
        week.addQuestion("which ladder?")
        let offer = try #require(week.startFromWeek(meeting.id, runs: []))
        let points = try #require(week.meeting(meeting.id)?.points)
        #expect(points.map(\.section) == [.saw, .next, .need])
        #expect(points.allSatisfy { $0.source?.entry != nil })
        #expect(week.startFromWeek(meeting.id, runs: []) == nil, "never over a plan that is there")
        week.write("one of my own", in: .did, of: meeting.id)
        offer.undo()
        #expect(week.meeting(meeting.id)?.points.map(\.words) == ["one of my own"])
    }

    @Test func aNoteBecomesAQuestionAndBack() throws {
        let week = open()
        week.log.addNote("odd band", tags: [.voice])
        let id = try #require(week.log.notes.first?.id)
        #expect(week.openQuestions.isEmpty)
        week.setQuestion(id, true)
        #expect(week.openQuestions.map(\.id) == [id])
        #expect(week.log.entry(id)?.note?.tags == [.voice, .question])
        week.setQuestion(id, false)
        #expect(week.log.entry(id)?.note == Note("odd band", tags: [.voice]))
    }

    /// Notes tagged before this page existed are on the list from the first day.
    @Test func oldQuestionsAreThere() {
        notes.saved = [LogEntry(.note(Note("from last month", tags: [.question])), at: F.start)]
        #expect(open().openQuestions.map(\.words) == ["from last month"])
    }

    @Test func theAnswerStaysWithTheQuestion() throws {
        let week = open()
        let id = try #require(week.addQuestion("repeat it?"))
        clock.now = F.at(60)
        week.answer(id, " yes, with fresh buffer ")
        #expect(week.openQuestions.isEmpty)
        let again = open()
        #expect(again.answeredQuestions.first?.mark.answer == "yes, with fresh buffer")
        #expect(again.answeredQuestions.first?.mark.doneAt == F.at(60))
        again.answer(id, "")
        #expect(again.answeredQuestions.first?.mark.answer == nil)
        #expect(again.answeredQuestions.count == 1)
    }

    @Test func tickingCanBeUndone() throws {
        let week = open()
        let id = try #require(week.addQuestion("repeat it?"))
        let offer = week.tick(try #require(week.log.entry(id)))
        #expect(week.openQuestions.isEmpty)
        offer.undo()
        #expect(week.openQuestions.count == 1)
        #expect(marks.saved.isEmpty)
    }

    @Test func undoOfADeletedQuestionBringsItsAnswerBack() throws {
        let week = open()
        let id = try #require(week.addQuestion("repeat it?"))
        week.answer(id, "yes")
        week.log.remove(id)
        #expect(week.answeredQuestions.isEmpty)
        week.log.undoRemove()
        #expect(week.answeredQuestions.first?.mark.answer == "yes")
    }

    @Test func anAnswerGoesAfterItsQuestionButNeverBecauseAPageWasUnreadable() throws {
        let week = open()
        let id = try #require(week.addQuestion("repeat it?"))
        week.answer(id, "yes")
        week.log.remove(id)
        sessions.unreadable = 1
        _ = open()
        #expect(marks.saved.count == 1)
        sessions.unreadable = 0
        _ = open()
        #expect(marks.saved.isEmpty)
    }

    @Test func theWordForThePIIsRemembered() {
        #expect(open().mentor == .pi)
        open().mentor = .name("Dr. Example")
        #expect(open().mentor == .name("Dr. Example"))
        #expect(MyWeekText(mentor: open().mentor).mentorName == "Dr. Example")
        for mentor in Mentor.common + [.name("advisor")] { #expect(Mentor(saved: mentor.saved) == mentor) }
        #expect(Mentor(saved: "name: ") == .pi)
        #expect(Mentor(saved: "something newer") == .pi)
    }

    @Test func aChangedDraftIsKeptAndGoesWithItsSession() throws {
        let week = open()
        week.log.start()
        let session = try #require(week.log.end())
        #expect(week.draft(of: session.id) == nil)
        week.saveDraft("my own words", of: session.id)
        #expect(open().draft(of: session.id) == "my own words")
        week.saveDraft(nil, of: session.id)
        #expect(drafts.saved.isEmpty)
        week.saveDraft("my own words", of: session.id)
        week.log.removeSession(session.id)
        #expect(open().draft(of: session.id) == nil)
        #expect(drafts.saved.isEmpty)
    }

    @Test func deletingTheRecordTakesEverythingAlong() throws {
        let week = open()
        week.answer(try #require(week.addQuestion("repeat it?")), "yes")
        week.put(LabMeeting(day: CalendarDay(F.start)))
        week.mentor = .name("Dr. Example")
        #expect(week.eraseEverything())
        #expect(marks.saved.isEmpty && meetings.saved.isEmpty)
        #expect(open().mentor == .pi)
    }

    @Test func aFileThatCannotBeWrittenIsReported() throws {
        let week = open()
        let id = try #require(week.addQuestion("repeat it?"))
        marks.isBroken = true
        week.answer(id, "yes")
        #expect(week.isNotSaved)
        #expect(week.answeredQuestions.count == 1)
    }

    /// The format of the first version. If this fails, change the code and never the text below.
    @Test func savedMarksStillOpen() throws {
        let saved = #"{"answer":"yes","doneAt":800000060,"id":"00000000-0000-0000-0000-000000000002"}"#
        let mark = try JSONDecoder().decode(NoteMark.self, from: Data(saved.utf8))
        #expect(mark.answer == "yes")
        #expect(mark.doneAt == Date(timeIntervalSinceReferenceDate: 800_000_060))
    }
}
