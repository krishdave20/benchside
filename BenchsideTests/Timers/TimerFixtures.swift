import Foundation

@testable import Benchside

/// Neutral programs. None of them is a real protocol.
enum TimerFixtures {
    /// Not a whole second, as a real start would be.
    static let start = Date(timeIntervalSinceReferenceDate: 800_000_000.123)

    static func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

    static func step(_ name: String, _ seconds: Double?) -> TimerProgram.Step {
        TimerProgram.Step(name: name, duration: seconds.map { TimeSpan($0, .seconds) })
    }

    /// 60 s, then 3 cycles of 10 + 20 s, then 30 s, then a hold. Timed steps end at 180 s.
    static let cycled = TimerProgram(stages: [
        .init(steps: [step("Step one", 60)], repeats: 1),
        .init(steps: [step("Step two", 10), step("Step three", 20)], repeats: 3),
        .init(steps: [step("Step four", 30)], repeats: 1),
        .init(steps: [step("Step five", nil)], repeats: 1),
    ])

    /// 60 s, a hold in the middle, then 30 s.
    static let heldInTheMiddle = TimerProgram(stages: [
        .init(steps: [step("Step one", 60), step("Step two", nil), step("Step three", 30)], repeats: 1)
    ])

    static func run(_ program: TimerProgram = cycled) throws -> TimerRun {
        try TimerRun(name: "Test", program: program, start: start)
    }

    static func single(_ seconds: Double) throws -> TimerRun {
        try TimerRun(name: "Test", duration: TimeSpan(seconds, .seconds), start: start)
    }
}
