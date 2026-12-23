import Foundation
import Testing

@testable import Benchside

/// Runs every protocol in the app through the readers, and prints how far they get.
@Suite struct StarterHelpTests {
    @Test func everyBundledStep() throws {
        let files = try #require(Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil))
        let steps = Starter.load(from: files).starters.flatMap(\.content.steps)
        let saved = steps.count { $0.timer != nil }
        let timed = steps.count { $0.timer != nil || !StepWaits.offers(for: $0).isEmpty || StepWaits.hasOpenTime($0) }
        let open = steps.count { $0.timer == nil && StepWaits.offers(for: $0).isEmpty && StepWaits.hasOpenTime($0) }
        let worked = steps.count { !StepCalculations.find(in: $0).isEmpty }
        print("Starter steps: \(steps.count). A timer: \(saved) saved, \(timed) with the text (\(open) only \"overnight\"). A calculator: \(worked).")
        #expect(timed > saved * 2)
        #expect(worked > 50)
        for step in steps {
            #expect(StepCalculations.find(in: step).count <= StepCalculations.most)
            // Whatever is offered has to start.
            for program in StepWaits.offers(for: step) { #expect(throws: Never.self) { try TimerRun(program: program, start: .now) } }
        }
    }

    /// What is said on arriving at a few of them, to read over.
    @MainActor @Test func arriving() throws {
        let files = try #require(Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil))
        let board = TimerBoard(alerts: FakeAlerts(), store: FakeTimerStore())
        let library = ItemKeeper<SavedProtocol>(store: FakeItemStore<SavedProtocol>())
        let log = SessionLog(sessions: FakeItemStore<Session>(), notes: FakeItemStore<LogEntry>())
        let desk = ProtocolDesk(runs: FakeItemStore<FollowedRun>(), library: library, timers: board, log: log, startsTimers: { false })
        let guide = StepGuide(desk: desk, library: library, board: board)
        var kinds: Set<String> = []
        for starter in Starter.load(from: files).starters.sorted(by: { $0.content.name < $1.content.name }) {
            let saved = try #require(library[try library.add(starter.content)])
            let id = try desk.start(saved)
            while desk[id]?.run.current != nil {
                let reply = guide.arrived(id)
                let kind = reply.offer.map { "\($0)".prefix(12) + "" } ?? (reply.text.contains("Say which") ? "range" : "none")
                if kinds.insert(kind).inserted { print("Arriving (\(starter.content.name)): \(reply.text)") }
                try desk.next(id)
            }
        }
        #expect(kinds.count > 3)
    }
}
