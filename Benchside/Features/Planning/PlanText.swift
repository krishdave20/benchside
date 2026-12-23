import Foundation

/// Words and times for the plan.
struct PlanText {
    func time(_ date: Date, on day: Date) -> String {
        Calendar.current.isDate(date, inSameDayAs: day)
            ? date.formatted(date: .omitted, time: .shortened)
            : date.formatted(.dateTime.weekday(.abbreviated).hour().minute())
    }

    func range(_ start: Int, _ end: Int, in day: DayBook.Day) -> String {
        Copy.text("plan.row.range", time(day.date(start), on: day.start), time(day.date(end), on: day.start))
    }

    /// Rounded up, so a short step does not read as 0 min.
    func minutes(_ seconds: Int) -> String { Copy.text("plan.minutes", String((seconds + 59) / 60)) }

    func spokenMinutes(_ seconds: Int) -> String { ProtocolText().counted("plan.minutes.spoken", (seconds + 59) / 60) }

    /// Why somebody is needed, in their own names for things.
    func reason(_ reason: BenchBreak.Reason) -> String {
        switch reason {
        case .timer(_, let name): TimerText().name(name)
        case .step(let step, let name): Copy.text("break.step", name, step)
        case .planned(let name): Copy.text("break.planned", name)
        }
    }

    /// The steps of one stretch of work, in their own words.
    func steps(_ group: [DayPlanner.Placed]) -> String { group.map(\.block.name).joined(separator: "\n") }
}
