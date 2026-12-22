import Foundation

/// Something a timer has to say at a set moment.
struct TimerAlert: Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        /// The timed steps are over. The program may still end in a hold.
        case finished
        /// A hold in the middle. Nothing more happens until someone moves on.
        case hold(TimerRun.Place)
        case cycle(TimerRun.Place)
        case step(TimerRun.Place)
    }

    var timer: TimerRun.ID
    var date: Date
    var kind: Kind

    /// The last alert this timer can give without someone touching it.
    var isFinal: Bool {
        switch kind {
        case .finished, .hold: true
        case .cycle, .step: false
        }
    }

    /// A step inside a cycle. These give way first when there are too many alerts.
    var isInsideCycle: Bool {
        if case .step(let place) = kind { place.isInCycle } else { false }
    }
}

extension TimerRun {
    /// Every alert still to come, soonest first, if nobody touches the timer.
    func upcomingAlerts(after date: Date) -> [TimerAlert] {
        guard phase(at: date) == .running else { return [] }
        let places = places
        guard let lastTimed = places.lastIndex(where: { $0.seconds != nil }) else { return [] }
        let now = position(at: date, in: places)
        var end = max(date, anchor).addingTimeInterval(-now.elapsed)
        var alerts: [TimerAlert] = []
        for index in now.index...lastTimed {
            guard let seconds = places[index].seconds else { break }
            end.addTimeInterval(seconds)
            let kind: TimerAlert.Kind
            if index == lastTimed {
                kind = .finished
            } else {
                let next = places[index + 1]
                kind = next.seconds == nil ? .hold(next) : next.startsCycle ? .cycle(next) : .step(next)
            }
            alerts.append(TimerAlert(timer: id, date: end, kind: kind))
        }
        return alerts
    }
}
