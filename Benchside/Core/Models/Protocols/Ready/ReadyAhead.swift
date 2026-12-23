import Foundation

/// Something to get ready, and what is known about when its step comes. Following a run and planning
/// a day both work from this.
struct ReadyAhead: Hashable, Sendable, Identifiable {
    let preparation: Preparation
    /// The step that needs it.
    let step: ProtocolStep
    /// Where that step is in the steps that were looked at, counted from 0.
    let index: Int
    /// The timed steps before it, added up. Counted from the start of the first step.
    let knownTime: TimeSpan
    /// The steps before it where nobody can say how long they take. If there are any, it is not
    /// known when this step comes.
    let untimed: [ProtocolStep.ID]

    /// Stays the same for the step, so it can be ticked off.
    var id: String { "\(step.id.uuidString)|\(preparation.id)" }
}

/// How long the timed steps take together, and how many steps have no time.
struct StepTimes: Hashable, Sendable {
    let known: TimeSpan
    let untimed: [ProtocolStep.ID]
}

extension Collection where Element == ProtocolStep {
    /// Everything to get ready for these steps, in order.
    var readyAhead: [ReadyAhead] {
        var seconds = 0.0
        var untimed: [ProtocolStep.ID] = []
        var found: [ReadyAhead] = []
        for (index, step) in enumerated() {
            found += step.toGetReady.map {
                ReadyAhead(preparation: $0, step: step, index: index, knownTime: TimeSpan(seconds, .seconds), untimed: untimed)
            }
            seconds += step.timedSeconds
            if !step.isFullyTimed { untimed.append(step.id) }
        }
        return found
    }

    var times: StepTimes {
        StepTimes(known: TimeSpan(reduce(0) { $0 + $1.timedSeconds }, .seconds), untimed: filter { !$0.isFullyTimed }.map(\.id))
    }
}

extension ProtocolStep {
    /// The timed parts, added up. Zero without a timer.
    var timedSeconds: Double {
        (timer?.stages ?? []).reduce(0) { total, stage in
            total + stage.steps.reduce(0) { $0 + ($1.duration?.value(in: .seconds) ?? 0) } * Double(stage.repeats)
        }
    }

    /// False without a timer, and if the timer waits for a tap on the way.
    var isFullyTimed: Bool { timer?.wholeSeconds != nil }
}
