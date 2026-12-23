import Foundation
import Testing

@testable import Benchside

/// Every line at a fixed moment. The steps are filler.
@MainActor @Suite struct RunCuesTests {
    private typealias F = ProtocolFixtures

    private final class Bench: TimerStarting {
        var now = ProtocolFixtures.start
        var runs: [TimerRun.ID: TimerRun] = [:]
        func start(name: String?, program: TimerProgram) throws -> TimerRun.ID {
            let run = try TimerRun(name: name, program: program, start: now)
            runs[run.id] = run
            return run.id
        }
    }

    private let bench = Bench()
    private let library = ItemKeeper<SavedProtocol>(store: FakeItemStore<SavedProtocol>())
    private let desk: ProtocolDesk
    private let cues: RunCues

    init() {
        let bench = bench
        let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>(), now: { bench.now })
        desk = ProtocolDesk(
            runs: FakeItemStore<FollowedRun>(), library: library, timers: bench, log: log, now: { bench.now }, startsTimers: { false })
        cues = RunCues(desk: desk, timer: { bench.runs[$0] }, leads: { ReadyLeads() }, now: { bench.now })
    }

    private func start(_ steps: [ProtocolStep], materials: [Material] = []) throws -> UUID {
        let id = try library.add(ProtocolContent(name: "Example", materials: materials, steps: steps))
        return try desk.start(#require(library[id]))
    }

    private func said(_ part: String) -> SpokenUpdate? { cues.spokenUpdates.first { $0.id.contains(part) } }

    @Test func aTimerSaysWhatIsNext() throws {
        let run = try start([ProtocolStep(name: "Wait", timer: F.minutes(5)), ProtocolStep(name: "Label the tubes", notes: "Use the blue pen.")])
        #expect(said("soon") == nil && said("timerEnded") == nil)
        try desk.startTimer(run)
        let soon = try #require(said("soon"))
        #expect(soon.due == F.at(180) && soon.expires == F.at(300))
        #expect(soon.text == "Coming up: Label the tubes. Use the blue pen.")
        let end = try #require(said("timerEnded"))
        #expect(end.due == F.at(300) && end.text == "Next: Label the tubes")
        // The same line at a later moment is still the same one.
        bench.now = F.at(310)
        #expect(said("timerEnded")?.id == end.id && said("timerEnded")?.due == F.at(300))
        #expect(desk[run]?.run.position == 0)
        try desk.next(run)
        #expect(said("timerEnded") == nil)
    }

    @Test func aShortOrPausedTimerGivesNoWarning() throws {
        let run = try start([ProtocolStep(name: "Wait", timer: F.minutes(1)), ProtocolStep(name: "Label the tubes")])
        try desk.startTimer(run)
        #expect(said("soon") == nil && said("timerEnded") != nil)
        let id = try #require(bench.runs.keys.first)
        bench.runs[id]?.pause(at: F.at(10))
        #expect(said("timerEnded") == nil)
    }

    @Test func gettingReadyFollowsTheClock() throws {
        let run = try start([
            ProtocolStep(name: "Wait", timer: F.minutes(30)), ProtocolStep(name: "Wait more", timer: F.minutes(5)),
            ProtocolStep(name: "Use the heat block", temperature: Temperature(42, .celsius)),
        ])
        // It is over 10 minutes away, and nobody knows from when.
        #expect(said("ready") == nil)
        try desk.startTimer(run)
        let ready = try #require(said("ready"))
        #expect(ready.due == F.at(25 * 60) && ready.expires == F.at(35 * 60))
        #expect(ready.text == "Step 3 needs the heat block at 42 degrees Celsius.")
        let item = try #require(desk[run])
        let shown = RunOutlook(item, timers: { bench.runs[$0] }, at: F.at(60), leads: ReadyLeads()).ready
        #expect(shown.map(\.startBy) == [F.at(25 * 60)])
        desk.gotReady(run, shown[0].id)
        #expect(said("ready") == nil)
        #expect(desk[run]?.isReady(shown[0].id) == true)
        try desk.finish(run)
        // Only for that run.
        let again = try desk.start(#require(library.items.first))
        #expect(desk[again]?.gotReady == nil)
    }

    @Test func withoutATimeItIsSaidAsThatStepStarts() throws {
        let run = try start([
            ProtocolStep(name: "Wait", timer: F.minutes(5)), ProtocolStep(name: "Label the tubes"), ProtocolStep(name: "Keep on ice"),
        ])
        try desk.startTimer(run)
        #expect(said("ready") == nil)
        bench.now = F.at(400)
        try desk.next(run)
        let ready = try #require(said("ready"))
        #expect(ready.due == F.at(400) && ready.text == "Step 3 needs ice.")
        let item = try #require(desk[run])
        #expect(RunOutlook(item, timers: { _ in nil }, at: F.at(400), leads: ReadyLeads()).ready.map(\.startBy) == [nil])
        try desk.next(run)
        #expect(said("ready") == nil)
    }

    @Test func theLinesQuoteTheStep() {
        let text = ReadyText()
        func line(_ step: ProtocolStep) -> [String] { step.toGetReady.map { text.line($0, step, number: 2) } }
        #expect(line(ProtocolStep(name: "Thaw the filler")) == ["Step 2 says: Thaw the filler."])
        #expect(line(ProtocolStep(name: "Preheat the oven")) == ["Step 2 needs the oven."])
        #expect(line(ProtocolStep(name: "Wait", temperature: Temperature(4, .celsius))) == ["Step 2 is at 4\u{A0}°C."])
        #expect(line(ProtocolStep(name: "Wait", ready: [Preparation(kind: .other, own: "Book the machine")])) == ["For step 2: Book the machine."])
        let spin = ProtocolStep(name: "Spin", temperature: Temperature(4, .celsius), speed: .rpm(RotationalSpeed(100, .rpm)))
        #expect(line(spin) == ["Step 2 needs the centrifuge at 4\u{A0}°C."])
    }

    @Test func beforeTheStartEverythingIsListed() throws {
        let run = try start(
            [ProtocolStep(name: "Wait", timer: F.minutes(65)), ProtocolStep(name: "Keep on ice"), ProtocolStep(name: "Label the tubes")],
            materials: [Material(name: "Material A", amount: .volume(Volume(5, .milliliters)))])
        #expect(cues.beforeStart(run) == [
            "Material A, 5 milliliters.", "Step 2 needs ice.", "The timed steps add up to 1 hour, 5 minutes.", "2 more steps aren't in that total.",
        ])
        #expect(said("before")?.text == "Before you start, there are 2 things on the list. The timed steps add up to 1 hour, 5 minutes. 2 more steps aren't in that total.")
        try desk.next(run)
        #expect(said("before") == nil)
    }

    @Test func anEarlierNoteComesBackWordForWord() throws {
        let steps = [ProtocolStep(name: "Label the tubes"), ProtocolStep(name: "Wait")]
        let first = try start(steps)
        #expect(said("lastTime") == nil)
        try desk.note(first, "Use the BLUE pen, not red")
        try desk.finish(first)
        // A later run without a note doesn't hide it.
        bench.now = F.at(86_400)
        try desk.finish(desk.start(#require(library.items.first)))
        bench.now = F.at(2 * 86_400)
        let run = try desk.start(#require(library.items.first))
        let note = try #require(said("lastTime"))
        let day = F.start.formatted(.dateTime.day().month(.wide).year())
        #expect(note.text == "On \(day) you wrote: Use the BLUE pen, not red")
        #expect(note.openText?.contains("BLUE") == false)
        #expect(note.due == F.at(2 * 86_400))
        try desk.next(run)
        #expect(said("lastTime") == nil)
    }

    @Test func theEndAsksOnce() throws {
        let run = try start([ProtocolStep(name: "Label the tubes")])
        #expect(said("wentHow") == nil)
        try desk.next(run)
        #expect(said("wentHow")?.text == "How did it go?")
        try desk.noteOnRun(run, "Fine")
        #expect(said("wentHow") == nil)
        try desk.finish(run)
        try desk.noteOnRun(run, "One more thing")
        #expect(desk[run]?.run.notesOnRun == ["Fine", "One more thing"])
        #expect(throws: ProtocolRun.Problem.emptyNote) { try desk.noteOnRun(run, " ") }
        #expect(cues.spokenUpdates.isEmpty)
    }
}
