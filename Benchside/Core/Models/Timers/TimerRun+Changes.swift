import Foundation

/// Each change happens at a given date and returns false if there was nothing to change.
extension TimerRun {
    @discardableResult mutating func pause(at date: Date) -> Bool {
        guard phase(at: date) == .running else { return false }
        settle(at: date)
        isPaused = true
        return true
    }

    @discardableResult mutating func resume(at date: Date) -> Bool {
        guard isPaused else { return false }
        anchor = date
        isPaused = false
        return true
    }

    /// Starts the next step now. Also ends a hold. A paused run stays paused.
    @discardableResult mutating func skip(at date: Date) -> Bool {
        let now = position(at: date, in: places)
        guard now.index < places.count else { return false }
        move(to: now.index + 1, at: date)
        return true
    }

    /// Starts the previous step again. On the first step, starts that one again.
    @discardableResult mutating func back(at date: Date) -> Bool {
        move(to: max(0, position(at: date, in: places).index - 1), at: date)
        return true
    }

    /// Matches the app to a machine that has just started cycle `cycle`.
    ///
    /// Uses the cycled stage the run is in. Outside one, it works only if the program has a
    /// single cycled stage, since otherwise the number could mean either.
    @discardableResult mutating func resync(toCycle cycle: Int, at date: Date) -> Bool {
        let cycled = program.stages.indices.filter { program.stages[$0].repeats > 1 }
        let stage: Int
        if let current = place(at: date), current.isInCycle {
            stage = current.stage
        } else if cycled.count == 1, let only = cycled.first {
            stage = only
        } else {
            return false
        }
        guard let target = places.firstIndex(where: { $0.stage == stage && $0.cycle == cycle }) else { return false }
        move(to: target, at: date)
        return true
    }

    private mutating func settle(at date: Date) {
        (index, elapsed) = position(at: date, in: places)
        anchor = max(date, anchor)
    }

    private mutating func move(to newIndex: Int, at date: Date) {
        let places = places
        index = newIndex
        elapsed = 0
        anchor = date
        // Only a step with a time can be paused.
        if !places.indices.contains(newIndex) || places[newIndex].seconds == nil { isPaused = false }
    }
}
