import Foundation
import Testing

@testable import Benchside

@MainActor @Suite struct LiveTimerTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let defaults: UserDefaults

    init() throws { defaults = try #require(UserDefaults(suiteName: "LiveTimerTests.\(UUID())")) }

    private func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

    private func step(_ name: String?, _ seconds: Double?) -> TimerProgram.Step {
        TimerProgram.Step(name: name, duration: seconds.map { TimeSpan($0, .seconds) })
    }
    private func run(_ steps: [TimerProgram.Step]) throws -> TimerRun { try run("Tea", steps) }
    private func run(_ name: String, _ steps: [TimerProgram.Step], repeats: Int = 1) throws -> TimerRun {
        try TimerRun(name: name, program: TimerProgram(stages: [.init(steps: steps, repeats: repeats)]), start: start)
    }

    // MARK: What is true

    @Test func itCountsToTheEndAndNamesWhatIsAhead() throws {
        let timer = try #require(LiveTimer(run("Tea", [step("Boil", 60), step("Steep", 120), step("Pour", 30)]), at: at(10)))
        #expect(timer.status == .counting(until: at(210), waitsThen: false))
        #expect(timer.coming == [.init(at: at(60), name: "Steep"), .init(at: at(180), name: "Pour")])
        #expect(try LiveTimer(run([step(nil, 60)]), at: at(60)) == nil)
    }

    @Test func itCountsOnlyToTheNextStepThatWaits() throws {
        let tea = try run([step("Boil", 60), step("Fetch milk", nil), step("Steep", 120)])
        let timer = try #require(LiveTimer(tea, at: start))
        #expect(timer.status == .counting(until: at(60), waitsThen: true))
        #expect(timer.coming.map(\.name) == ["Fetch milk"])
        #expect(LiveTimer(tea, at: at(90))?.status == .waiting(step: "Fetch milk"))
    }

    @Test func aPausedTimerHasNoClockTimes() throws {
        var tea = try run([step("Boil", 60), step("Steep", 120)])
        let isPaused = tea.pause(at: at(20))
        #expect(isPaused)
        let timer = try #require(LiveTimer(tea, at: at(500)))
        #expect(timer.status == .paused(left: 160) && timer.coming.isEmpty && timer.until == nil)
    }

    /// The one rule above all: a cycle number would be wrong as soon as the app is suspended.
    @Test func aCycleNumberIsNeverShown() throws {
        let pcr = try run("Rounds", [step("One", 10), step("Two", 20)], repeats: 35)
        let states = try [0, 5, 31, 500, 1000].map { try #require(LiveTimerText().state(for: [pcr], at: at($0))) }
        for state in states {
            #expect(state.rows == states[0].rows, "The same whichever cycle it is on.")
            #expect(state.rows[0].line.contains("35") && state.rows[0].coming.isEmpty)
        }
    }

    @Test func staggeredSamplesListWhatToDoWithTheTime() throws {
        let stagger = Stagger(samples: 3, each: 300, gap: 30)
        let samples = try TimerRun(name: "Samples", program: stagger.program(name: StaggerText().name), start: start)
        let row = try #require(LiveTimerText().state(for: [samples], at: at(1))?.rows.first)
        #expect(row.coming.map(\.at) == [30, 60, 300, 330, 360].map(at))
        for (moment, name) in zip(row.coming, samples.program.stages[0].steps.dropFirst()) {
            #expect(moment.words.contains(moment.at.formatted(date: .omitted, time: .shortened)))
            #expect(moment.words.localizedCaseInsensitiveContains(try #require(name.name)))
        }
    }

    @Test func oneThatOutlivesTheDisplayIsLeftOut() throws {
        let hour = 3600.0
        let short = try run("Short", [step(nil, 7 * hour)]), long = try run("Long", [step(nil, 16 * hour)])
        #expect(LiveTimer.all([long, short], at: start).map(\.name) == ["Short"])
        #expect(LiveTimer.all([long], at: at(9 * hour)).map(\.name) == ["Long"])
        #expect(LiveTimerText().state(for: [long], at: start) == nil)
    }

    @Test func theMostPressingComeFirst() throws {
        var paused = try run("Paused", [step(nil, 5)])
        paused.pause(at: start)
        let runs = try [paused, run("Late", [step(nil, 90)]), run("Soon", [step(nil, 30)]), run("Waits", [step(nil, nil)])]
        let state = try #require(LiveTimerText().state(for: runs, at: start))
        #expect(state.rows.map(\.name) == ["Waits", "Soon", "Late"])
        #expect(state.more == Copy.text("live.more.one", "1"))
    }

    /// iOS refuses more than 4 KB.
    @Test func theLongestNamesStillFit() throws {
        let name = String(repeating: "👩🏽‍🔬 é", count: 60)
        let runs = try (0..<9).map { try run("\(name)\($0)", (0..<20).map { step("\(name)\($0)", 60) }) }
        for count in [1, 3, 9] {
            let state = try #require(LiveTimerText().state(for: Array(runs.prefix(count)), at: start))
            #expect(try JSONEncoder().encode(state).count < 3_900)
        }
    }

    // MARK: Showing it

    private final class FakeLive: LiveShowing {
        var isAllowed = true
        var refuses = false
        var status = LiveStatus.none
        var states: [TimerActivityState] = []
        var staleAt: Date?
        var starts = 0, ends = 0
        /// True while a start is under way, and `isHeld` keeps it there.
        var isStarting = false, isHeld = false
        func start(_ state: TimerActivityState, staleAt: Date?, now: Date) async {
            isStarting = true
            repeat { await Task.yield() } while isHeld
            isStarting = false
            if refuses { return }
            (status, self.staleAt) = (.shown(since: now), staleAt)
            states.append(state)
            starts += 1
        }
        func update(_ state: TimerActivityState, staleAt: Date?) async {
            await Task.yield()
            self.staleAt = staleAt
            states.append(state)
        }
        func end() async { (status, ends) = (.none, ends + 1) }
    }

    private final class Clock { var now = Date(timeIntervalSinceReferenceDate: 800_000_000) }

    @Test func itStartsMovesAlongAndEnds() async throws {
        let port = FakeLive(), clock = Clock()
        let board = LiveTimerBoard(port: port, defaults: defaults, now: { clock.now })
        let tea = try run([step("Boil", 60), step("Steep", 120)])
        await board.show([tea])
        #expect(port.starts == 1 && port.staleAt == at(60) && board.nextChange() == at(60))
        await board.show([tea])
        #expect(port.states.count == 1, "Nothing changed, so nothing is sent.")
        clock.now = at(61)
        await board.show([tea])
        #expect(port.starts == 1 && port.states.last?.rows.first?.coming.isEmpty == true && board.nextChange() == at(180))
        clock.now = at(181)
        await board.show([tea])
        #expect(port.ends == 1 && port.status == .none && board.nextChange() == nil)
    }

    @Test func aDisplayThatWouldRunOutIsRenewed() async throws {
        let port = FakeLive(), clock = Clock()
        let board = LiveTimerBoard(port: port, defaults: defaults, now: { clock.now })
        let long = try run([step(nil, 10 * 3600)])
        await board.show([long])
        #expect(port.starts == 0)
        clock.now = at(3 * 3600)
        await board.show([long])
        #expect(port.starts == 1 && port.status == .shown(since: at(3 * 3600)))
        clock.now = at(3 * 3600 + 60)
        await board.show([long])
        #expect(port.starts == 1, "It lasts until eleven hours in, and the timer ends after ten.")
    }

    @Test func swipedAwayItStaysAwayUntilAnotherTimer() async throws {
        let port = FakeLive(), clock = Clock()
        let board = LiveTimerBoard(port: port, defaults: defaults, now: { clock.now })
        var tea = try run([step(nil, 600)])
        await board.show([tea])
        port.status = .putAway
        tea.pause(at: at(5))
        await board.show([tea])
        #expect(port.starts == 1)
        await board.show([tea, try run("Toast", [step(nil, 60)])])
        #expect(port.starts == 2)
    }

    /// Past the limit the status is none, but iOS can leave the ended one on the Lock Screen.
    @Test func oneThatIOSEndedIsClearedToo() async throws {
        let port = FakeLive(), clock = Clock()
        let board = LiveTimerBoard(port: port, defaults: defaults, now: { clock.now })
        await board.show([try run([step(nil, 7 * 3600)])])
        clock.now = at(9 * 3600)
        port.status = .none
        await board.show([])
        #expect(port.ends == 1)
    }

    @Test(arguments: [true, false])
    func swipedAwayItStaysAwayAfterARelaunch(seen: Bool) async throws {
        let port = FakeLive(), clock = Clock()
        let tea = try run([step(nil, 7 * 3600)])
        let board = LiveTimerBoard(port: port, defaults: defaults, now: { clock.now })
        await board.show([tea])
        port.status = .putAway
        // Either the app saw the swipe before it was closed, or it was closed at the time.
        if seen { await board.show([tea]) }

        // iOS has forgotten it by the next launch.
        let next = FakeLive()
        clock.now = at(60)
        await LiveTimerBoard(port: next, defaults: defaults, now: { clock.now }).show([tea])
        let again = LiveTimerBoard(port: next, defaults: defaults, now: { clock.now })
        await again.show([tea])
        #expect(next.starts == 0)
        await again.show([tea, try run("Toast", [step(nil, 600)])])
        #expect(next.starts == 1)
    }

    @Test func swipedAwayItStaysAwayPastTheLimit() async throws {
        let port = FakeLive(), clock = Clock()
        let board = LiveTimerBoard(port: port, defaults: defaults, now: { clock.now })
        var tea = try run([step(nil, 7 * 3600)])
        await board.show([tea])
        port.status = .putAway
        tea.pause(at: at(5))
        await board.show([tea])
        port.status = .none
        clock.now = at(9 * 3600)
        await board.show([tea])
        #expect(port.starts == 1)
    }

    @Test func oneThatRanOutOrWasRefusedIsNotTakenForASwipe() async throws {
        let port = FakeLive(), clock = Clock()
        var tea = try run([step(nil, 7 * 3600)])
        tea.pause(at: at(5))
        await LiveTimerBoard(port: port, defaults: defaults, now: { clock.now }).show([tea])
        port.status = .none
        clock.now = at(9 * 3600)
        port.refuses = true
        let board = LiveTimerBoard(port: port, defaults: defaults, now: { clock.now })
        await board.show([tea])
        #expect(port.starts == 1)
        port.refuses = false
        await board.show([tea])
        #expect(port.starts == 2)
    }

    @Test func turnedOffAndOnAgainItComesBack() async throws {
        let port = FakeLive(), clock = Clock()
        let board = LiveTimerBoard(port: port, defaults: defaults, now: { clock.now })
        let tea = try run([step(nil, 600)])
        await board.show([tea])
        (port.isAllowed, port.status) = (false, .none)
        await board.show([tea])
        port.isAllowed = true
        await board.show([tea])
        #expect(port.starts == 2)
    }

    @Test func turnedOffInSettingsNothingIsSent() async throws {
        let port = FakeLive()
        port.isAllowed = false
        await LiveTimerBoard(port: port, defaults: defaults).show([try TimerRun(name: "Tea", duration: TimeSpan(5, .minutes), start: .now)])
        #expect(port.states.isEmpty)
    }

    @Test func theLatestTimersLandLast() async throws {
        let port = FakeLive(), clock = Clock()
        let board = LiveTimerBoard(port: port, defaults: defaults, now: { clock.now })
        let one = try run("One", [step(nil, 60)]), two = try run("Two", [step(nil, 90)])
        // The second comes while the first is still on its way. Two `async let` promise no order.
        port.isHeld = true
        let first = Task { await board.show([one]) }
        await until { port.isStarting }
        let second = Task { await board.show([two]) }
        await settle()
        port.isHeld = false
        await first.value
        await second.value
        #expect(port.states.last?.rows.map(\.name) == ["Two"])
    }
}
