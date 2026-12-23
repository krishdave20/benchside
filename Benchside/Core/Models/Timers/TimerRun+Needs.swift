import Foundation

extension TimerProgram {
    /// Cycles at set temperatures, so a thermocycler moves through the steps without anybody there.
    var runsItself: Bool { stages.contains { $0.repeats > 1 && $0.steps.contains { $0.temperature != nil } } }
}

extension TimerRun {
    /// When someone next has to be there. Nil unless it is counting down.
    ///
    /// A machine that cycles is left alone until a hold or the end. In any other program the next
    /// step may be something to do, so the end of this one counts. That can call someone back too
    /// early, and never too late.
    func nextNeed(at date: Date) -> Date? {
        guard phase(at: date) == .running else { return nil }
        guard program.runsItself else {
            return timeLeftInStep(at: date).map { max(date, anchor).addingTimeInterval($0.value(in: .seconds)) }
        }
        let places = places
        let now = position(at: date, in: places)
        let seconds = places[now.index...].prefix { $0.seconds != nil }.reduce(0) { $0 + ($1.seconds ?? 0) }
        return max(date, anchor).addingTimeInterval(seconds - now.elapsed)
    }
}
