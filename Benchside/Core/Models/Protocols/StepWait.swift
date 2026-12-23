import Foundation

/// One time to wait in a step, and how often: "3 x 5 min".
struct StepWait: Hashable, Sendable {
    /// Two digits are more than any step repeats by hand.
    static let mostTimes = 99

    var time: TimeSpan
    var count = 1
}

/// Several waits in one step are a `TimerProgram` that holds between them, so nothing goes on until
/// someone says so. This is the same format as every other program, and older saved data has it too.
extension TimerProgram {
    /// Nil if there are none.
    static func waits(_ waits: [StepWait]) -> TimerProgram? {
        let times = waits.flatMap { Array(repeating: $0.time, count: max(0, $0.count)) }
        guard let first = times.first else { return nil }
        let steps = times.dropFirst().reduce(into: [Step(duration: first)]) { steps, time in
            // A step with no time holds until someone moves on.
            steps += [Step(), Step(duration: time)]
        }
        return TimerProgram(stages: [Stage(steps: steps, repeats: 1)])
    }

    /// The waits, if this is one time or was made from several. Nil for any other program, such as
    /// one with temperatures or cycles. Equal times in a row are counted together.
    var waits: [StepWait]? {
        guard stages.count == 1, let stage = stages.first, stage.repeats == 1, stage.steps.count % 2 == 1 else { return nil }
        var waits: [StepWait] = []
        for (index, step) in stage.steps.enumerated() {
            guard step.name == nil, step.temperature == nil, (step.duration == nil) == (index % 2 == 1) else { return nil }
            guard let time = step.duration else { continue }
            if waits.last?.time == time { waits[waits.count - 1].count += 1 } else { waits.append(StepWait(time: time)) }
        }
        return waits
    }
}

extension TimerRun {
    /// Which wait of a step is under way, counted from 1. Nil if there is only one, for other programs,
    /// and once all are done.
    func waitPlace(at date: Date) -> (number: Int, count: Int)? {
        let count = (program.waits ?? []).reduce(0) { $0 + $1.count }
        let index = position(at: date, in: places).index
        guard count > 1, places.indices.contains(index) else { return nil }
        // While it holds, the wait before the hold is the one that just ended.
        return (index / 2 + 1, count)
    }

    /// While it holds: the timed part that starts when someone moves on.
    func nextWait(at date: Date) -> StepWait? {
        guard phase(at: date) == .holding else { return nil }
        let index = position(at: date, in: places).index + 1
        return places.indices.contains(index) ? places[index].step.duration.map { StepWait(time: $0) } : nil
    }
}
