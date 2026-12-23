import Foundation

/// Several samples that each need the same time, begun one after another so one person can keep up.
///
/// Times are whole seconds after the first start.
struct Stagger: Hashable, Sendable {
    enum Signal: Hashable, Sendable {
        case start(Int)
        case stop(Int)
    }

    struct Moment: Hashable, Sendable {
        let at: Int
        /// More than one if they fall together. Stops first, because those samples are out of time.
        let signals: [Signal]
    }

    /// Two moments with less than one gap between them.
    struct Collision: Hashable, Sendable {
        let first: Signal
        let second: Signal
        /// Zero if they fall together.
        let apart: Int
    }

    /// Two signals each. More would not fit in the alerts iOS allows next to other timers.
    static let sampleRange = 2...24
    static let gapRange = 5...600

    let samples: Int
    let each: Int
    /// From one sample to the next: how long the person needs for one.
    let gap: Int

    init(samples: Int, each: Int, gap: Int) {
        self.samples = min(max(samples, Self.sampleRange.lowerBound), Self.sampleRange.upperBound)
        self.each = max(1, each)
        self.gap = min(max(gap, Self.gapRange.lowerBound), Self.gapRange.upperBound)
    }

    /// In order of time.
    var moments: [Moment] {
        let all = (0..<samples).flatMap { index in
            [(at: index * gap + each, signal: Signal.stop(index + 1)), (at: index * gap, signal: .start(index + 1))]
        }
        return Dictionary(grouping: all, by: \.at).sorted { $0.key < $1.key }.map { at, found in
            Moment(at: at, signals: found.map(\.signal).sorted { $0.rank < $1.rank })
        }
    }

    var end: Int { (samples - 1) * gap + each }

    /// Starts are always a gap apart, and so are stops. Only a stop and a start can meet.
    var collisions: [Collision] {
        moments.flatMap { moment in
            zip(moment.signals, moment.signals.dropFirst()).map { Collision(first: $0, second: $1, apart: 0) }
        } + zip(moments, moments.dropFirst()).compactMap { one, two in
            guard two.at - one.at < gap, let first = one.signals.last, let second = two.signals.first else { return nil }
            return Collision(first: first, second: second, apart: two.at - one.at)
        }
    }

    /// How many can go in one round with every moment a full gap apart. Nil if not even two can.
    var mostWithoutCollision: Int? {
        let most = each / gap
        return most >= Self.sampleRange.lowerBound ? most : nil
    }

    /// One timer for all of them. Each step is named for what to do as it begins, so its alert says
    /// that, and pausing holds every sample's time together.
    func program(name: ([Signal]) -> String) -> TimerProgram {
        let moments = moments
        let steps = moments.enumerated().map { index, moment in
            TimerProgram.Step(
                name: name(moment.signals),
                duration: moments.indices.contains(index + 1) ? TimeSpan(Double(moments[index + 1].at - moment.at), .seconds) : nil)
        }
        return TimerProgram(stages: [.init(steps: steps, repeats: 1)])
    }
}

extension Stagger.Signal {
    fileprivate var rank: Int { if case .stop = self { 0 } else { 1 } }
}

extension TimerRun {
    /// The name of the step after this one. Nil at the end, or if it has none.
    func nextStepName(at date: Date) -> String? {
        let places = places
        let next = position(at: date, in: places).index + 1
        return places.indices.contains(next) ? places[next].step.name : nil
    }

    /// Waiting on the very last step, with no temperature to keep. Only clearing is left.
    func isOnlyWaitingToBeCleared(at date: Date) -> Bool {
        let places = places
        let now = position(at: date, in: places).index
        return now == places.count - 1 && places.count > 1 && places[now].seconds == nil && places[now].step.temperature == nil
    }
}
