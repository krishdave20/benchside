import Foundation
import Testing

@testable import Benchside

@Suite struct SessionTests {
    private typealias F = TimerFixtures

    private func note(_ text: String, _ seconds: Double) -> LogEntry { LogEntry(.note(Note(text)), at: F.at(seconds)) }

    private func texts(_ session: Session) -> [String] {
        session.entries.compactMap { $0.note?.text }
    }

    // MARK: Entries

    @Test func entriesStayInOrderOfTime() throws {
        var session = Session(startedAt: F.start)
        try session.add(note("b", 20))
        try session.add(note("a", 10))
        try session.add(note("c", 20))
        #expect(texts(session) == ["a", "b", "c"])
        #expect(session.lastActivity == F.at(20))
    }

    @Test func aCorrectionKeepsTheOriginal() throws {
        var session = Session(startedAt: F.start)
        let entry = note("anneal at 85", 10)
        try session.add(entry)
        try session.correct(entry.id, to: .note(Note("anneal at 58")), at: F.at(20))
        try session.correct(entry.id, to: .note(Note("anneal at 58")), at: F.at(25))
        try session.correct(entry.id, to: .note(Note("anneal at 58 °C")), at: F.at(30))
        let kept = try #require(session[entry.id])
        #expect(kept.content == .note(Note("anneal at 58 °C")))
        #expect(kept.earlier.map(\.content) == [.note(Note("anneal at 85")), .note(Note("anneal at 58"))])
        #expect(kept.at == entry.at)
        #expect(throws: Session.Problem.unknownEntry) { try session.correct(UUID(), to: .note(Note("x")), at: F.at(40)) }
    }

    @Test func blankNotesAndEndlessNumbersAreRefused() {
        var session = Session(startedAt: F.start)
        #expect(throws: Session.Problem.emptyNote) { try session.add(note(" \n", 1)) }
        let endless = LogEntry(.reading(LoggedValue("mass", .mass(Mass(.infinity, .grams)))), at: F.at(1))
        #expect(throws: Session.Problem.badValue) { try session.add(endless) }
        #expect(session.entries.isEmpty)
    }

    @Test func afterTheEndOnlyNotesGoIn() throws {
        var session = Session(startedAt: F.start)
        try session.end(at: F.at(60))
        #expect(session.duration(at: F.at(500)) == TimeSpan(60, .seconds))
        try session.add(note("gel worked", 90))
        #expect(throws: Session.Problem.ended) {
            try session.add(LogEntry(.reading(LoggedValue("cycles", .count(3))), at: F.at(90)))
        }
        #expect(throws: Session.Problem.ended) { try session.end(at: F.at(99)) }
    }

    @Test func aClockSetBackNeverGivesANegativeSession() throws {
        var session = Session(startedAt: F.start)
        try session.end(at: F.at(-100))
        #expect(session.endedAt == F.start)
    }

    // MARK: Values

    @Test func calculationsAreSearchableByValue() throws {
        let stock = MassConcentration(100, .milligramsPerMilliliter)
        let record = try Dilution.stockVolume(
            stock: stock, target: MassConcentration(100, .microgramsPerMilliliter),
            finalVolume: Volume(50, .milliliters)).record
        let values = LogEntry(.calculation(LoggedCalculation(record, reagent: "ampicillin")), at: F.start).values
        #expect(values.count == record.inputs.count + record.results.count)
        #expect(values.first { $0.label == "ampicillin stock concentration" }?.value == .massConcentration(stock))
        // 100 mg/mL to 100 µg/mL is 1 in 1000, and 50 mL / 1000 = 50 µL.
        guard case .volume(let volume) = values.first(where: { $0.label == "ampicillin stock volume" })?.value else {
            Issue.record("no stock volume")
            return
        }
        #expect(abs(volume.value(in: .microliters) - 50) < 1e-9)
    }

    @Test func aTimerProgramGivesItsTemperaturesAndTimes() {
        let step = TimerProgram.Step(name: "anneal", temperature: Temperature(58, .celsius), duration: TimeSpan(30, .seconds))
        let program = TimerProgram(stages: [.init(steps: [step], repeats: 35)])
        let event = TimerEvent(timer: UUID(), name: "PCR", kind: .started(program))
        #expect(LogEntry(.timer(event), at: F.start).values == [
            LoggedValue("anneal temperature", .temperature(Temperature(58, .celsius))),
            LoggedValue("anneal time", .time(TimeSpan(30, .seconds))),
            LoggedValue("cycles", .count(35)),
        ])
    }

    @Test func fieldNamesReadAsWords() {
        #expect(Field.finalVolume.words == "final volume")
        #expect(Field.a260.words == "a260")
    }

    // MARK: Timers

    @Test func timersAreWrittenDownWithTheirRealTimes() throws {
        var session = Session(startedAt: F.start)
        let (short, long) = (try F.single(60), try F.single(600))
        try session.follow(TimerSet(runs: [short, long]), from: TimerSet(), at: F.start)
        // Looked at again long after the first one ran out, as after a locked phone.
        try session.follow(TimerSet(runs: [short, long]), from: TimerSet(runs: [short, long]), at: F.at(300))
        try session.follow(TimerSet(runs: [long]), from: TimerSet(runs: [short, long]), at: F.at(310))
        try session.follow(TimerSet(), from: TimerSet(runs: [long]), at: F.at(320))
        let events = session.entries.compactMap { entry -> (UUID, TimerEvent.Kind, Date)? in
            if case .timer(let event) = entry.content { (event.timer, event.kind, entry.at) } else { nil }
        }
        #expect(events.map(\.0) == [short.id, long.id, short.id, long.id])
        #expect(events.map(\.1) == [.started(short.program), .started(long.program), .finished, .stopped])
        for (event, expected) in zip(events, [F.start, F.start, F.at(60), F.at(320)]) {
            #expect(abs(event.2.timeIntervalSince(expected)) < 0.01)
        }
    }

    @Test func aTimerFromBeforeTheSessionIsLeftOut() throws {
        var session = Session(startedAt: F.at(10))
        let run = try F.single(60)
        try session.follow(TimerSet(runs: [run]), from: TimerSet(runs: [run]), at: F.at(100))
        try session.follow(TimerSet(), from: TimerSet(runs: [run]), at: F.at(110))
        #expect(session.entries.isEmpty)
    }

    @Test func aHoldAtTheEndCountsAsFinished() throws {
        let run = try F.run()
        #expect(run.timedStepsEnded(at: F.at(179)) == nil)
        let end = try #require(run.timedStepsEnded(at: F.at(1000)))
        #expect(abs(end.timeIntervalSince(F.at(180))) < 0.01)
        #expect(try F.run(F.heldInTheMiddle).timedStepsEnded(at: F.at(1000)) == nil)
    }

    @Test func looseEndsAreTimersStillGoing() throws {
        let done = try F.single(60)
        var paused = try F.single(600)
        paused.pause(at: F.at(10))
        let running = try F.single(900)
        let ends = Session.looseEnds(TimerSet(runs: [done, paused, running]), at: F.at(100))
        #expect(ends == [
            .timer(running.id, name: "Test", endsAt: running.estimatedFinish(at: F.at(100))),
            .timer(paused.id, name: "Test", endsAt: nil),
        ])
    }

    // MARK: Forgotten

    @Test func aQuietSessionLooksForgotten() throws {
        var session = Session(startedAt: F.start)
        try session.add(note("a", 100))
        let limit = 100 + Session.quietLimit
        #expect(!session.looksForgotten(TimerSet(), at: F.at(limit - 1)))
        #expect(session.looksForgotten(TimerSet(), at: F.at(limit)))
        #expect(!session.looksForgotten(TimerSet(runs: [try F.single(limit + 50)]), at: F.at(limit)))
        // It has been answered, so it waits as long again.
        try session.confirmOpen(at: F.at(limit))
        #expect(!session.looksForgotten(TimerSet(), at: F.at(limit + 10)))
        #expect(session.looksForgotten(TimerSet(), at: F.at(limit * 2)))
        #expect(!session.isEnded)
        try session.end(at: F.at(limit * 2))
        #expect(!session.looksForgotten(TimerSet(), at: F.at(limit * 9)))
    }
}
