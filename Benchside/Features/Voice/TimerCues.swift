import Foundation

/// What the timers have to say, and what happened while the app was away.
@MainActor final class TimerCues: SpokenUpdateSource {
    /// How long before the end to say so, for timers long enough for it.
    static let headsUp: TimeInterval = 120
    static let shortest: TimeInterval = 240
    /// How early to point out two that end together.
    static let clashLead: TimeInterval = 300
    /// How long to wait before asking if anybody is there.
    static let stillThere: TimeInterval = 300
    private static let fresh: TimeInterval = 120
    static let lines = 3

    private let timers: () -> TimerSet
    private let now: () -> Date
    private let text = TimerText()
    /// The last tap or word. After a timer ended, this shows that somebody came.
    var lastSeen: Date
    /// From leaving the app to coming back.
    private(set) var absence: ClosedRange<Date>?

    init(timers: @escaping () -> TimerSet, now: @escaping () -> Date = { .now }) {
        self.timers = timers
        self.now = now
        lastSeen = now()
    }

    func cameBack(after left: Date) {
        let date = now()
        guard left < date else { return }
        absence = left...date
        lastSeen = date
    }

    var spokenUpdates: [SpokenUpdate] {
        let date = now()
        let set = timers()
        let away = set.runs.filter { ended($0, at: date).map { absence?.contains($0) == true } == true }
        return set.runs.flatMap { cues($0, at: date) } + clashes(set, at: date) + (away.isEmpty ? [] : [whileAway(away)])
    }

    private func ended(_ run: TimerRun, at date: Date) -> Date? {
        run.phase(at: date) == .finished ? run.estimatedFinish(at: date) : nil
    }

    private func cues(_ run: TimerRun, at date: Date) -> [SpokenUpdate] {
        let phase = run.phase(at: date)
        guard phase == .running || phase == .finished, let end = run.estimatedFinish(at: date) else { return [] }
        let name = text.name(run.name)
        // Said together with the others that ended in the meantime.
        if absence?.contains(end) == true, phase == .finished { return [] }
        var cues = [update(run, "done", due: end, for: Self.fresh, text: done(name, run))]
        // A thermocycler needs time to heat and cool, so its last two minutes are a guess.
        if !run.finishIsEstimate, seconds(run) >= Self.shortest {
            let due = end.addingTimeInterval(-Self.headsUp)
            // Much later, "two minutes" would be wrong.
            cues.append(update(run, "soon", due: due, for: 15, text: Copy.text("update.timer.soon", name)))
        }
        if phase == .finished, lastSeen < end {
            let due = end.addingTimeInterval(Self.stillThere)
            cues.append(update(run, "still", due: due, for: 30, text: Copy.text("update.timer.still", name)))
        }
        return cues
    }

    private func seconds(_ run: TimerRun) -> TimeInterval { run.places.compactMap(\.seconds).reduce(0, +) }

    /// Now and then a light line, never next to a number.
    private func done(_ name: String, _ run: TimerRun) -> String {
        let fact = Copy.text("update.timer.done", name)
        let pick = Int(run.id.uuid.0) % (Self.lines * 3)
        guard Jokes.shared.isOn, pick < Self.lines, !name.contains(where: \.isNumber) else { return fact }
        return "\(fact) \(Copy.text("update.timer.line.\(pick + 1)"))"
    }

    private func clashes(_ set: TimerSet, at date: Date) -> [SpokenUpdate] {
        set.clashes(at: date).compactMap { clash in
            guard let first = set[clash.first], let second = set[clash.second],
                let end = first.estimatedFinish(at: date) else { return nil }
            return SpokenUpdate(
                id: "timer.clash.\(first.id).\(second.id)", topic: .timer, due: end.addingTimeInterval(-Self.clashLead),
                // Two minutes before the end, each one speaks for itself.
                expires: end.addingTimeInterval(-Self.headsUp),
                text: Copy.text("update.timer.clash", text.name(first.name), text.name(second.name)))
        }
    }

    private func whileAway(_ runs: [TimerRun]) -> SpokenUpdate {
        let back = absence?.upperBound ?? now()
        let names = runs.map { text.name($0.name) }.formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
        return SpokenUpdate(
            id: "timer.away.\(Int(back.timeIntervalSinceReferenceDate))", topic: .timer, due: back,
            expires: back.addingTimeInterval(60), text: Copy.text("update.timer.away", names))
    }

    private func update(_ run: TimerRun, _ kind: String, due: Date, for seconds: TimeInterval, text: String) -> SpokenUpdate {
        SpokenUpdate(
            id: "timer.\(run.id).\(kind)", topic: .timer, due: due, expires: due.addingTimeInterval(seconds), text: text)
    }
}
