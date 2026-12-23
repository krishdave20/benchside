import Foundation

/// How long someone can be away: "Getting coffee, how long have I got?"
///
/// It counts only what is known, and names what it cannot count. It never says that leaving is
/// fine, because it knows nothing about the experiment itself.
struct BenchBreak: Hashable, Sendable {
    enum Reason: Hashable, Sendable {
        case timer(TimerRun.ID, name: String?)
        /// A step of a protocol under way.
        case step(String, of: String)
        /// A protocol in the plan that has not begun.
        case planned(String)
    }

    struct Need: Hashable, Sendable {
        let reason: Reason
        let date: Date
        /// From the plan, or from a machine that takes extra time to heat and cool.
        let isEstimate: Bool
    }

    /// Something in the plan, as it stands at the moment of asking.
    struct Planned: Hashable, Sendable {
        enum Moment: Hashable, Sendable {
            case now
            case at(Date)
            /// The step in hand is a wait with this timer. The step after it has to be started by hand,
            /// even if that one is a wait too.
            case after(TimerRun.ID)
            /// A wait that nothing is timing.
            case unknown
        }

        let reason: Reason
        let moment: Moment
    }

    /// Waiting for someone already.
    private(set) var now: [Reason] = []
    /// Soonest first.
    private(set) var coming: [Need] = []
    /// Timers that are paused and waits that nothing is timing.
    private(set) var uncounted: [Reason] = []

    var next: Need? { now.isEmpty ? coming.first : nil }
    var isEmpty: Bool { now.isEmpty && coming.isEmpty && uncounted.isEmpty }

    init(timers: TimerSet, planned: [Planned], at date: Date) {
        // A timer whose step is named by the plan is not listed a second time.
        var covered: Set<TimerRun.ID> = []
        for item in planned {
            switch item.moment {
            case .now: now.append(item.reason)
            case .at(let due): coming.append(Need(reason: item.reason, date: due, isEstimate: true))
            case .unknown: uncounted.append(item.reason)
            case .after(let id):
                guard let run = timers[id] else { uncounted.append(item.reason); continue }
                covered.insert(id)
                add(item.reason, run, at: date)
            }
        }
        for run in timers.runs where !covered.contains(run.id) { add(.timer(run.id, name: run.name), run, at: date) }
        coming.sort { $0.date < $1.date }
    }

    private mutating func add(_ reason: Reason, _ run: TimerRun, at date: Date) {
        switch run.phase(at: date) {
        case .finished, .holding: now.append(reason)
        case .paused: uncounted.append(reason)
        case .running:
            guard let due = run.nextNeed(at: date) else { return }
            coming.append(Need(reason: reason, date: due, isEstimate: run.finishIsEstimate))
        }
    }
}
