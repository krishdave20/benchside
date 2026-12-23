import Foundation
import Testing

@testable import Benchside

@Suite struct LabMeetingTests {
    private typealias W = WeekFixtures
    private let zone = TimeZone.gmt

    private func date(_ day: CalendarDay, hour: Int = 12) -> Date {
        day.date(in: zone).addingTimeInterval(Double(hour - 12) * 3600)
    }

    @Test func gatheringStartsAtTheMeetingBefore() throws {
        var first = LabMeeting(day: try W.day(2026, 1, 5))
        var second = LabMeeting(kind: .update, day: try W.day(2026, 1, 12))
        let now = date(try W.day(2026, 1, 11))
        #expect(second.gatheringStart(among: [first, second], now: now, in: zone) == date(first.day, hour: 0))
        first.minute = 15 * 60
        #expect(second.gatheringStart(among: [first, second], now: now, in: zone) == date(first.day, hour: 15))
        // A later meeting does not count.
        #expect(first.gatheringStart(among: [first, second], now: now, in: zone) == date(try W.day(2025, 12, 29), hour: 0))
        second.since = try W.day(2026, 1, 8)
        #expect(second.gatheringStart(among: [first, second], now: now, in: zone) == date(try W.day(2026, 1, 8), hour: 0))
    }

    @Test func aTimeIsOptionalAndSurvivesATrip() throws {
        var meeting = LabMeeting(day: try W.day(2026, 1, 12))
        #expect(meeting.start(in: zone) == nil)
        meeting.setTime(date(try W.day(2026, 3, 3), hour: 14), in: zone)
        #expect(meeting.minute == 14 * 60)
        #expect(meeting.start(in: zone) == date(meeting.day, hour: 14))
        meeting.minute = 5000
        #expect(meeting.start(in: zone) == nil)
    }

    @Test func pointsMoveOnlyInTheirSection() throws {
        var meeting = LabMeeting(day: try W.day(2026, 1, 12))
        for word in ["a", "b", "c"] { meeting.add(.init(.did, word)) }
        meeting.add(.init(.aim, "why"))
        func did() -> [String] { meeting.points(in: .did).map(\.words) }
        let a = try #require(meeting.points(in: .did).first).id
        // `#expect` cannot call something that changes the meeting, so that happens first.
        let isPastTheTop = meeting.move(a, by: -1)
        let isMoved = meeting.move(a, by: 1)
        #expect(!isPastTheTop && isMoved)
        #expect(did() == ["b", "a", "c"])
        meeting.move(in: .did, from: [0], to: 3)
        #expect(did() == ["a", "c", "b"])
        meeting.move(in: .did, from: [2], to: 0)
        #expect(did() == ["b", "a", "c"])
        meeting.move(in: .did, from: [7], to: 0)
        #expect(did() == ["b", "a", "c"])
        #expect(meeting.ordered.map(\.words) == ["why", "b", "a", "c"])
    }

    @Test func aRemovedPointGoesBackWhereItWas() throws {
        var meeting = LabMeeting(day: try W.day(2026, 1, 12))
        for word in ["a", "b", "c"] { meeting.add(.init(.did, word)) }
        let before = meeting
        let point = meeting.points[1]
        let index = meeting.remove(point.id)
        #expect(meeting.points.count == 2)
        meeting.add(point, at: index)
        #expect(meeting == before)
        meeting.reword(point.id, "  ")
        #expect(meeting == before)
    }

    /// Another kind of meeting has fewer sections, and must not hide what was already written.
    @Test func changingTheKindLosesNothing() throws {
        var meeting = LabMeeting(day: try W.day(2026, 1, 12))
        meeting.add(.init(.aim, "why"))
        meeting.kind = .oneToOne
        #expect(meeting.sections == [.need, .did, .saw, .next, .aim])
        #expect(meeting.ordered.map(\.words) == ["why"])
    }

    /// The format of the first version. If this fails, change the code and never the text below.
    @Test func savedMeetingsStillOpen() throws {
        let saved = #"""
            {"id":"00000000-0000-0000-0000-000000000001","kind":"presenting","day":{"year":2026,"month":1,"day":12},"minute":840,
            "targetMinutes":10,"hiddenGaps":["notes.x"],"heard":"try it again","points":[{"id":"00000000-0000-0000-0000-000000000002",
            "section":"need","words":"which ladder?","source":{"entry":"00000000-0000-0000-0000-000000000003"}}]}
            """#
        let meeting = try JSONDecoder().decode(LabMeeting.self, from: Data(saved.utf8))
        #expect(meeting.points.first?.source?.entry?.uuidString.hasSuffix("3") == true)
        #expect(try JSONDecoder().decode(LabMeeting.self, from: JSONEncoder().encode(meeting)) == meeting)
    }

    @Test func theClockSaysWhenTimeIsUp() {
        let start = ProtocolFixtures.start
        let clock = PracticeClock(startedAt: start, target: 60)
        #expect(clock.elapsed(at: start.addingTimeInterval(-5)) == 0)
        #expect(clock.over(at: start.addingTimeInterval(60)) == nil)
        #expect(clock.over(at: start.addingTimeInterval(65.9)) == 5)
        #expect(PracticeClock(startedAt: start).over(at: .distantFuture) == nil)
        #expect(PracticeClock.digits(65) == "1:05")
        #expect(PracticeClock.digits(3725) == "62:05")
    }
}

@Suite struct MeetingMaterialTests {
    private typealias W = WeekFixtures
    private typealias F = ProtocolFixtures

    @Test func itGathersFromTheRangeAndWhateverIsStillOpen() throws {
        let old = try W.session([W.note("ancient"), W.note("old question", [.question])], start: F.at(-100_000))
        let new = try W.session([
            .reading(LoggedValue("annealing temperature", .temperature(Temperature(58, .celsius)))), W.note("faint band"),
            W.note("order tips", [.toDo]), W.note("clean the bench", [.toDo]), W.note("settled", [.question]),
        ])
        let notes = (old.entries + new.entries).filter(\.isNote)
        let done = new.entries[3].id, asked = new.entries[4].id
        let run = FollowedRun(run: try F.run())
        var closed = try F.run()
        try closed.end(at: F.at(10))
        let material = MeetingMaterial(
            sessions: [new, old], notes: notes, runs: [run, FollowedRun(run: closed)], since: F.at(-10), until: F.at(9999)
        ) { id in
            var mark = NoteMark(id: id)
            if id == done || id == asked { mark.doneAt = F.at(500) }
            return mark
        }
        func words(_ section: LabMeeting.Section) -> [String] {
            material.items(in: section).map { item in
                switch item.what {
                case .session: "session"
                case .run(let run): run.name
                case .entry(let entry): entry.note?.text ?? entry.values[0].label
                }
            }
        }
        // Nothing in the record says what someone wanted to find out, so nothing is offered.
        #expect(words(.aim).isEmpty)
        #expect(words(.did) == ["session", "annealing temperature", "clean the bench"])
        #expect(words(.saw) == ["faint band"])
        #expect(Set(words(.next)) == ["Example", "order tips"])
        #expect(words(.need) == ["old question"])
        #expect(material.items(in: .saw).first?.source.session == new.id)
        #expect(Set(material.items.map(\.id)).count == material.items.count)
    }
}

@Suite struct RecordGapTests {
    private typealias W = WeekFixtures
    private typealias F = ProtocolFixtures

    private func find(_ sessions: [Session], _ runs: [FollowedRun] = []) -> [RecordGap.Kind] {
        RecordGap.find(sessions: sessions, runs: runs, since: F.at(-10), until: F.at(100_000)).map(\.kind)
    }

    @Test func aGelWithoutAControlInTheNotes() throws {
        #expect(find([try W.session([W.step("Run the gel"), W.note("lane 3 is faint")])]) == [.noControl(of: "gel")])
    }

    @Test(arguments: [
        "lane 1 is the control", "NTC clean", "WT in lane 2", "untreated looks fine", "témoin lane 4", "neg ctrl ok", "контроль ok",
    ])
    func anythingThatCouldBeAControlKeepsItQuiet(note: String) throws {
        #expect(find([try W.session([W.step("Run the gel"), W.note(note)])]).isEmpty)
    }

    @Test func aControlInTheStepCountsToo() throws {
        #expect(find([try W.session([W.step("Load gel", notes: "control first"), W.note("fine")])]).isEmpty)
        #expect(find([try W.session([W.step("Load control on gel"), W.note("fine")])]).isEmpty)
    }

    /// A plan is not a gel that was run.
    @Test func aGelThatIsOnlyMentionedIsNotAGap() throws {
        #expect(find([try W.session([W.step("Mix"), W.note("pour a gel tomorrow")])]).isEmpty)
        #expect(find([try W.session([W.step("Run the gel", .skipped(reason: "no agarose", at: F.start)), W.note("later")])]).isEmpty)
    }

    @Test func aSessionWithoutNotes() throws {
        #expect(find([try W.session([W.step("Run the gel")])]) == [.noNotes])
        #expect(find([try W.session([])]).isEmpty)
        #expect(find([try W.session([W.step("Mix")], ended: false)]).isEmpty)
        #expect(find([try W.session([W.step("Mix")], start: F.at(-5000))]).isEmpty)
    }

    @Test func aStepWithoutAReason() throws {
        let kinds = find([try W.session([
            W.step("Wash", .skipped(reason: nil, at: F.start)), W.step("Spin", .stopped(reason: nil, at: F.start)),
            W.step("Dry", .skipped(reason: "no time", at: F.start)), W.note("done"),
        ])])
        #expect(kinds == [.noReason(step: "Wash", wasSkipped: true), .noReason(step: "Spin", wasSkipped: false)])
    }

    /// Skipped by mistake, then reopened and done.
    @Test func aSkipThatWasTakenBackIsNotAGap() throws {
        var run = try F.run()
        try run.skip(at: F.at(1))
        let skipped = LogEntry.Content.step(StepEvent(run: run.id, protocolName: "Example", step: run.steps[0]))
        let session = try W.session([skipped, W.note("ok")])
        #expect(find([session], [FollowedRun(run: run)]).count == 1)
        try run.reopenLast(at: F.at(2))
        try run.next(at: F.at(3))
        #expect(find([session], [FollowedRun(run: run)]).isEmpty)
    }

    @Test func aProtocolClosedEarly() throws {
        var run = try F.run()
        try run.next(at: F.at(1))
        #expect(find([], [FollowedRun(run: run)]).isEmpty)
        try run.end(at: F.at(2))
        #expect(find([], [FollowedRun(run: run)]) == [.unmarkedSteps(2, of: "Example")])
    }

    /// They are about the notes. None of them may sound like a verdict.
    @Test func theWordsAreAboutTheNotes() throws {
        let kinds: [RecordGap.Kind] = [
            .noControl(of: "pcr"), .noNotes, .noReason(step: "Wash", wasSkipped: true), .noReason(step: "Wash", wasSkipped: false),
            .unmarkedSteps(1, of: "Example"), .unmarkedSteps(2, of: "Example"),
        ]
        for kind in kinds {
            let words = MeetingText().words(RecordGap(id: "x", kind: kind, source: .init(), at: F.start), in: nil).lowercased()
            #expect(!words.contains("%") && !words.contains("week.gap"))
            for word in ["should", "wrong", "mistake", "failed", "forgot", "invalid", "missing"] { #expect(!words.contains(word), "\(words)") }
        }
    }
}

@MainActor @Suite struct MeetingInMyWeekTests {
    private typealias W = WeekFixtures
    private let week: MyWeek
    private let meetings = FakeItemStore<LabMeeting>()

    init() throws {
        week = MyWeek(
            log: SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { ProtocolFixtures.start }),
            marks: FakeItemStore<NoteMark>(), meetings: meetings, drafts: FakeItemStore<MethodsDraft>(),
            defaults: try #require(UserDefaults(suiteName: "meeting.\(UUID())")), now: { ProtocolFixtures.start })
    }

    @Test func whatIsNeededBecomesAQuestionAndItsAnswerAToDo() throws {
        let meeting = LabMeeting(day: CalendarDay(ProtocolFixtures.start))
        week.put(meeting)
        #expect(week.comingMeetings.count == 1)
        week.write("a new pipette", in: .need, of: meeting.id)
        week.write("it was blue", in: .saw, of: meeting.id)
        let saved = try #require(week.meeting(meeting.id))
        let question = try #require(week.questions(in: saved).first)
        #expect(week.openQuestions.map(\.id) == [question.id])
        #expect(saved.points(in: .saw).first?.source == nil)
        week.answer(question.id, "yes, order one")
        let toDo = try #require(week.addToDo("order a pipette", from: .init(id: question.id, words: "yes, order one")))
        #expect(week.toDos(from: question.id).map(\.id) == [toDo])
        #expect(week.openToDos.map(\.id) == [toDo])
        // A to-do is not on the list of questions, and its origin survives being ticked off and on.
        #expect(week.openQuestions.isEmpty)
        week.setDone(toDo, true)
        week.setDone(toDo, false)
        #expect(week.mark(toDo).origin?.id == question.id)
    }

    @Test func deletingCanBeUndone() throws {
        let meeting = LabMeeting(day: CalendarDay(ProtocolFixtures.start))
        week.put(meeting)
        week.write("one", in: .did, of: meeting.id)
        week.write("two", in: .did, of: meeting.id)
        let full = try #require(week.meeting(meeting.id))
        week.removePoint(full.points[0], from: meeting.id).undo()
        #expect(week.meeting(meeting.id) == full)
        week.removeMeeting(full).undo()
        #expect(meetings.saved == [full])
    }

    @Test func thePaperHoldsOnlyWhatWasPicked() throws {
        var meeting = LabMeeting(day: CalendarDay(ProtocolFixtures.start))
        meeting.add(.init(.saw, "a faint band"))
        meeting.add(.init(.need, "which ladder?"))
        let paper = MeetingText(week: MyWeekText(mentor: .name("Dr. Example"))).paper(meeting)
        #expect(paper.parts.count == 2)
        #expect(paper.parts.last?.heading?.contains("Dr. Example") == true)
        #expect(paper.text.contains("- a faint band\n"))
        #expect(paper.pdf()?.starts(with: Data("%PDF".utf8)) == true)
        // Too long for one page, and still all there.
        meeting.add(.init(.saw, Array(repeating: "a long line about a gel", count: 900).joined(separator: " ")))
        #expect(try #require(MeetingText().paper(meeting).pdf()).count > 0)
    }
}
