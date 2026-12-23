import Foundation

/// What can be said about a timer that will still be true when nobody updates it.
struct LiveTimer: Hashable, Sendable {
    enum Status: Hashable, Sendable {
        /// `waitsThen` if someone has to do something at that moment before the rest can run.
        case counting(until: Date, waitsThen: Bool)
        /// On a step with no set time.
        case waiting(step: String?)
        /// Nil if it was paused on a step with no set time.
        case paused(left: TimeInterval?)
    }

    struct Moment: Hashable, Sendable {
        let at: Date
        let name: String
    }

    let id: TimerRun.ID
    let name: String?
    let status: Status
    /// The total for each stage that repeats. Never the one it is on.
    let cycles: [Int]
    let isEstimate: Bool
    /// The named steps ahead, up to the next one that waits.
    let coming: [Moment]

    /// Nil once it has finished.
    init?(_ run: TimerRun, at date: Date) {
        let places = run.places
        let now = run.position(at: date, in: places)
        guard places.indices.contains(now.index) else { return nil }
        id = run.id
        name = run.name
        cycles = run.program.stages.map(\.repeats).filter { $0 > 1 }
        isEstimate = run.finishIsEstimate

        // Up to the next step that waits, or the end.
        let stop = places[now.index...].firstIndex { $0.seconds == nil } ?? places.count
        let begin = max(date, run.anchor).addingTimeInterval(-now.elapsed)
        var ends = begin
        var ahead: [Moment] = []
        for index in now.index..<stop {
            ends += places[index].seconds ?? 0
            let next = index + 1
            if places.indices.contains(next), let name = places[next].step.name { ahead.append(Moment(at: ends, name: name)) }
        }
        if run.isPaused {
            status = .paused(left: stop == now.index ? nil : ends.timeIntervalSince(max(date, run.anchor)))
        } else if stop == now.index {
            status = .waiting(step: places[stop].step.name)
        } else {
            // A hold at the very end, such as 4 °C, is the end.
            status = .counting(until: ends, waitsThen: places[stop...].contains { $0.seconds != nil })
        }
        // Written out, 35 cycles would be a hundred lines, and they fire alerts of their own.
        if case .counting = status, cycles.isEmpty { coming = ahead } else { coming = [] }
    }

    var until: Date? { if case .counting(let until, _) = status { until } else { nil } }

    /// iOS ends a Live Activity after eight hours, and takes it off the Lock Screen up to four hours
    /// later. See "Displaying live data with Live Activities" in Apple's documentation.
    static let systemLimit: TimeInterval = 8 * 60 * 60

    /// The ones to show, most pressing first. One that ends after iOS would have taken the display
    /// away is left out. Its alert still comes, and it joins in when the app is opened later on.
    static func all(_ runs: [TimerRun], at date: Date) -> [LiveTimer] {
        runs.compactMap { LiveTimer($0, at: date) }
            .filter { $0.until.map { $0 < date.addingTimeInterval(systemLimit) } ?? true }
            .enumerated().sorted { ($0.element.rank, $0.offset) < ($1.element.rank, $1.offset) }.map(\.element)
    }

    private var rank: TimeInterval {
        switch status {
        case .waiting: -.infinity
        case .counting(let until, _): until.timeIntervalSinceReferenceDate
        case .paused: .infinity
        }
    }
}
