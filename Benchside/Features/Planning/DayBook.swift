import Foundation
import Observation

/// The plan for the day, worked out against what has really happened so far.
@MainActor @Observable final class DayBook {
    private(set) var plan: DayPlan
    private let library: ItemKeeper<SavedProtocol>
    let desk: ProtocolDesk
    private let board: any TimerLooking
    private let defaults: UserDefaults
    let now: () -> Date
    private static let key = "day.plan"
    /// What is on the calendars the person ticked. Set once, by the app.
    @ObservationIgnored var calendar: @MainActor () -> [PlanMeeting] = { [] }

    init(
        library: ItemKeeper<SavedProtocol>, desk: ProtocolDesk, board: any TimerLooking,
        defaults: UserDefaults = .standard, now: @escaping () -> Date = { .now }
    ) {
        self.library = library
        self.desk = desk
        self.board = board
        self.defaults = defaults
        self.now = now
        plan = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(DayPlan.self, from: $0) }
            ?? DayPlan(startsAt: now())
    }

    /// Every change is saved at once.
    func change(_ edit: (inout DayPlan) -> Void) {
        var new = plan
        edit(&new)
        guard new != plan else { return }
        plan = new
        defaults.set(try? JSONEncoder().encode(new), forKey: Self.key)
    }

    func clear() {
        plan = DayPlan(startsAt: now())
        defaults.removeObject(forKey: Self.key)
    }

    /// Call when the plan comes on screen. A plan from an earlier day becomes today's.
    func refresh() { change { $0.roll(to: now()) } }

    // MARK: Looking

    enum State: Hashable { case waiting, underWay(UUID), done }

    struct Row: Identifiable, Hashable {
        let id: UUID
        let name: String
        let state: State
        /// Steps still to do.
        let steps: [ProtocolStep]
        let missing: [ProtocolStep]
        let notBefore: Date?
        /// The timer of the step in hand, if it was started and is still on the board.
        var timer: TimerRun.ID?
        var materials: [Material] = []
        /// Empty if it is done, or if a time is missing.
        var placed: [DayPlanner.Placed] = []
    }

    struct Day: Hashable {
        /// What the seconds in the plan count from.
        let start: Date
        let rows: [Row]
        let plan: DayPlanner.Plan
        /// Those left out too.
        var meetings: [PlanMeeting] = []

        func date(_ seconds: Int) -> Date { start.addingTimeInterval(Double(seconds)) }
    }

    /// What is in the plan, without any times.
    var rows: [Row] { plan.items.compactMap(row) }

    /// The whole day as it looks at `date`. Nothing that has not begun is planned in the past, so a
    /// late start moves the rest by itself.
    func day(at date: Date) -> Day {
        // Whole minutes, so the times on screen do not flicker.
        let minute = Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 60).rounded(.down) * 60)
        let rows = rows
        let isRunning = rows.contains { if case .underWay = $0.state { true } else { false } }
        let start = isRunning ? minute : max(minute, plan.startsAt)
        let jobs = rows.compactMap { row -> DayPlanner.Job? in
            guard row.state != .done else { return nil }
            var firstLeft: Int?
            var isUnderWay = false
            if case .underWay(let run) = row.state {
                isUnderWay = true
                firstLeft = timeLeft(run, at: date)
            }
            guard let blocks = plan.blocks(row.steps, firstLeft: firstLeft) else { return nil }
            // One that is not under way waits for the start of the day, even if another began early.
            let earliest = max(row.notBefore ?? .distantPast, plan.startsAt)
            return .init(
                id: row.id, blocks: blocks, earliest: max(0, Int(earliest.timeIntervalSince(start).rounded(.up))),
                isUnderWay: isUnderWay)
        }
        let meetings = Self.meetings(calendar(), from: start, rows: rows)
        let made = DayPlanner.plan(jobs, lunch: plan.lunch(from: start), meetings: .init(meetings, from: start))
        return Day(
            start: start,
            rows: rows.map { row in
                var row = row
                row.placed = made.blocks(of: row.id)
                return row
            }, plan: made, meetings: meetings)
    }

    func pastLeaving(_ day: Day) -> Int? { plan.pastLeaving(from: day.start, to: day.date(day.plan.end)) }

    /// How long a step took before, in minutes. Nil until there are a few finished runs to go by.
    func usualTime(_ step: ProtocolStep, in protocolID: UUID) -> ClosedRange<Int>? {
        UsualTime.minutes(for: step, in: desk.finished(of: protocolID).map(\.run))
    }

    /// Protocols that can be picked: the ones with steps.
    var choices: [SavedProtocol] { library.items.filter { !$0.content.steps.isEmpty }.byName }

    /// Nil if the protocol is gone and nothing was started.
    private func row(_ item: DayPlan.Item) -> Row? {
        // One started from the Protocols tab counts too.
        let run = desk.underWay(of: item.protocolID) ?? item.run.flatMap { desk[$0] }
        if let run {
            let left = run.run.isEnded ? [] : run.run.steps.filter { !$0.isSettled }.map(\.step)
            return Row(
                id: item.id, name: run.name, state: run.run.isEnded ? .done : .underWay(run.id), steps: left,
                missing: plan.missing(left), notBefore: nil, timer: timer(run)?.id,
                materials: run.run.original.materials)
        }
        guard let saved = library[item.protocolID] else { return nil }
        let steps = saved.content.steps
        return Row(
            id: item.id, name: saved.content.name, state: .waiting, steps: steps, missing: plan.missing(steps),
            notBefore: item.notBefore, materials: saved.content.materials)
    }

    /// What is left on the timer of the step in hand, in seconds. Nil if it has none running.
    func timeLeft(_ id: UUID, at date: Date) -> Int? {
        guard let timer = desk[id].flatMap(timer) else { return nil }
        if timer.phase(at: date) == .finished { return 0 }
        return timer.estimatedFinish(at: date).map { Int($0.timeIntervalSince(date).rounded(.up)) }
    }

    /// The timer of the step in hand.
    private func timer(_ item: FollowedRun) -> TimerRun? {
        item.run.steps.first { !$0.isSettled }.flatMap { item.timers[$0.id] }.flatMap(board.timer)
    }

    // MARK: Doing

    /// Starts an item, or goes back to it. Returns the run to follow.
    func start(_ id: DayPlan.Item.ID) throws -> UUID? {
        if let open = desk.underWay(of: id) { return open.id }
        guard let saved = library[id] else { return nil }
        let run = try desk.start(saved)
        change { plan in
            guard let index = plan.items.firstIndex(where: { $0.id == id }) else { return }
            plan.items[index].run = run
        }
        return run
    }
}

/// What the plan needs from the timers. `TimerBoard` is the real one.
@MainActor protocol TimerLooking: AnyObject {
    func timer(_ id: TimerRun.ID) -> TimerRun?
}
