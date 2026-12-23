import Foundation

/// Which planned work fits while something else runs by itself. It goes by the times alone.
enum GapFinder {
    /// The next stretch with free hands, in seconds from the start of the plan.
    struct Gap: Hashable, Sendable {
        let job: UUID
        /// The wait that makes the gap.
        let step: String
        let start: Int
        let end: Int
        var seconds: Int { end - start }
    }

    /// A protocol that has not begun.
    struct Candidate: Sendable {
        let id: UUID
        let steps: [Step]
    }

    struct Step: Hashable, Sendable {
        let name: String
        /// Nil if nobody has said how long it takes.
        let seconds: Int?
        let isHandsOn: Bool
    }

    /// The first steps of a protocol, up to where it can be left alone.
    struct Fit: Hashable, Sendable {
        let id: UUID
        let steps: [String]
        /// Zero if the protocol opens with a wait, which only has to be started.
        let seconds: Int
    }

    struct Untimed: Hashable, Sendable {
        let id: UUID
        let step: String
    }

    struct Filling: Hashable, Sendable {
        var fits: [Fit] = []
        /// Left out, because a step has no time. Named, so nobody thinks it was weighed.
        var untimed: [Untimed] = []
    }

    /// `busy` is what cannot move: lunch, and hands-on steps of protocols under way. A gap ends where
    /// the next of those begins.
    static func next(_ waits: [DayPlanner.Placed], around busy: [Range<Int>]) -> Gap? {
        for wait in waits.sorted(by: { $0.start < $1.start }) where !wait.block.isHandsOn {
            guard !busy.contains(where: { $0.contains(wait.start) }) else { continue }
            let end = min(wait.end, busy.map(\.lowerBound).filter { $0 > wait.start }.min() ?? wait.end)
            // Under a minute is no gap to speak of.
            if end - wait.start >= 60 { return Gap(job: wait.job, step: wait.block.name, start: wait.start, end: end) }
        }
        return nil
    }

    /// Only work that ends where the protocol waits by itself, or ends. Nobody is told to stop halfway
    /// through a stretch of hands-on steps.
    static func fill(_ gap: Gap, with candidates: [Candidate]) -> Filling {
        candidates.reduce(into: Filling()) { filling, candidate in
            let work = candidate.steps.prefix(while: \.isHandsOn)
            if let step = work.first(where: { $0.seconds == nil }) {
                filling.untimed.append(Untimed(id: candidate.id, step: step.name))
                return
            }
            let seconds = work.reduce(0) { $0 + ($1.seconds ?? 0) }
            let steps = work.isEmpty ? candidate.steps.prefix(1).map(\.name) : work.map(\.name)
            if !steps.isEmpty, seconds <= gap.seconds {
                filling.fits.append(Fit(id: candidate.id, steps: steps, seconds: seconds))
            }
        }
    }
}
