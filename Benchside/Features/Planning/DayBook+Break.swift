import Foundation

extension DayBook {
    /// How long until a timer or the plan needs someone. For voice and touch alike.
    func benchBreak(_ timers: TimerSet, at date: Date) -> BenchBreak {
        let day = day(at: date)
        return BenchBreak(timers: timers, planned: day.rows.compactMap { planned($0, in: day, at: date) }, at: date)
    }

    private func planned(_ row: Row, in day: Day, at date: Date) -> BenchBreak.Planned? {
        switch row.state {
        case .done: return nil
        case .waiting:
            // One that could begin right now waits for the person, and not the other way round.
            guard let start = row.placed.first.map({ day.date($0.start) }), start.timeIntervalSince(date) > 60 else { return nil }
            return .init(reason: .planned(row.name), moment: .at(start))
        case .underWay:
            guard let current = row.steps.first else { return nil }
            let inHand = BenchBreak.Reason.step(current.name, of: row.name)
            if timing(current, in: row.id).isHandsOn { return .init(reason: inHand, moment: .now) }
            guard let timer = row.timer else { return .init(reason: inHand, moment: .unknown) }
            // After the last step there is nothing to name, so the timer speaks for itself.
            guard row.steps.count > 1 else { return nil }
            return .init(reason: .step(row.steps[1].name, of: row.name), moment: .after(timer))
        }
    }
}
