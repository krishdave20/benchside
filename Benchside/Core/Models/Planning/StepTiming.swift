import Foundation

extension DayPlan {
    /// How long a step takes, and who says so.
    struct Timing: Hashable, Sendable {
        enum Source: Hashable, Sendable {
            /// Written in the protocol, and changed there.
            case written
            /// The person said so, for the plan.
            case said
            /// From finished runs.
            case usual
            /// Nobody knows. It stands in for a short piece of work.
            case estimate
            /// A wait without a time. Nothing is made up for one, since its length can matter.
            case unset
        }
        /// Nil only if it is `unset`.
        var seconds: Int?
        var isHandsOn: Bool
        var source: Source

        var isWritten: Bool { source == .written }
        var isAbout: Bool { source == .usual || source == .estimate }
    }

    /// What stands in for a hands-on step nobody has timed.
    static let plainEstimate = 5 * 60

    /// A step's own time comes first, then what the person said, then how long it usually took them.
    /// Work without any of these gets a plain estimate. A wait without one stays open.
    func timing(_ step: ProtocolStep, usual: ClosedRange<Int>? = nil) -> Timing {
        let answer = answers[step.id].flatMap { $0.step == step.name ? $0 : nil }
        let isHandsOn = answer?.isHandsOn ?? !step.isWait
        if let written = step.timer?.wholeSeconds { return Timing(seconds: written, isHandsOn: isHandsOn, source: .written) }
        if let said = answer?.seconds { return Timing(seconds: said, isHandsOn: isHandsOn, source: .said) }
        if let usual {
            return Timing(seconds: (usual.lowerBound + usual.upperBound + 1) / 2 * 60, isHandsOn: isHandsOn, source: .usual)
        }
        return isHandsOn
            ? Timing(seconds: Self.plainEstimate, isHandsOn: true, source: .estimate)
            : Timing(seconds: nil, isHandsOn: false, source: .unset)
    }

    /// `firstLeft` is what is left of a first step already under way.
    func blocks(
        _ steps: [ProtocolStep], firstLeft: Int? = nil, usual: (ProtocolStep) -> ClosedRange<Int>? = { _ in nil }
    ) -> [DayPlanner.Block] {
        steps.enumerated().map { index, step in
            let timing = timing(step, usual: usual(step))
            let left = index == 0 ? firstLeft : nil
            return DayPlanner.Block(
                step: step.id, name: step.name, seconds: left ?? timing.seconds ?? 0, isHandsOn: timing.isHandsOn,
                isAbout: left == nil && timing.isAbout, isUnset: left == nil && timing.source == .unset)
        }
    }
}

extension ProtocolStep {
    /// True if the step seems to run by itself. A timer, a temperature or a spin says so, and otherwise
    /// the words do. It is only used to decide what may be estimated, so a doubtful one counts as a wait.
    var isWait: Bool {
        if timer != nil || temperature != nil || speed != nil { return true }
        let words = name.lowercased().split { !$0.isLetter }
        return words.contains { word in
            Self.waitingWords.contains(String(word)) || Self.waitingStems.contains { word.hasPrefix($0) }
        }
    }

    private static let waitingWords: Set = [
        "wait", "let", "leave", "rest", "sit", "stand", "overnight", "until", "run", "dry", "cool", "chill", "heat", "boil", "warm",
        "soak", "shake", "rock", "stain", "destain", "block", "spin", "grow", "freeze", "thaw", "digest", "ligate", "transfer",
    ]
    private static let waitingStems = ["incubat", "centrifug", "waiting", "resting", "cooling", "drying", "soaking", "shaking"]
}
