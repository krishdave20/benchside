import Foundation
import Observation

/// The plan for the day, worked out against what has really happened so far. What somebody asked for is
/// kept, and everything else is looked up each time, so nothing in it can be out of date.
@MainActor @Observable final class DayBook {
    private var saved: DayPlan
    let library: ItemKeeper<SavedProtocol>
    let desk: ProtocolDesk
    private let board: any TimerLooking
    private let defaults: UserDefaults
    let now: () -> Date
    private static let key = "day.plan"
    /// Set once, by the app.
    @ObservationIgnored var sources = DaySources()

    init(
        library: ItemKeeper<SavedProtocol>, desk: ProtocolDesk, board: any TimerLooking,
        defaults: UserDefaults = .standard, now: @escaping () -> Date = { .now }
    ) {
        self.library = library
        self.desk = desk
        self.board = board
        self.defaults = defaults
        self.now = now
        saved = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(DayPlan.self, from: $0) }
            ?? DayPlan(startsAt: now())
    }

    /// Always today's. One from an earlier day has moved on by the time anybody sees it.
    var plan: DayPlan {
        var plan = saved
        plan.roll(to: now())
        return plan
    }

    /// Every change is saved at once.
    func change(_ edit: (inout DayPlan) -> Void) {
        var new = plan
        edit(&new)
        guard new != saved else { return }
        saved = new
        defaults.set(try? JSONEncoder().encode(new), forKey: Self.key)
    }

    /// A change of mind, which is no delay. Returns how to take it back.
    @discardableResult func replan(_ edit: (inout DayPlan) -> Void) -> @MainActor () -> Void {
        let old = plan
        change {
            edit(&$0)
            $0.expected = nil
        }
        return { self.change { $0 = old } }
    }

    func clear() {
        saved = DayPlan(startsAt: now())
        defaults.removeObject(forKey: Self.key)
    }

    // MARK: Looking

    enum State: Hashable { case waiting, underWay(UUID), done }

    /// A protocol.
    struct Row: Identifiable, Hashable {
        let id: UUID
        let name: String
        let state: State
        /// Steps still to do.
        let steps: [ProtocolStep]
        /// Waits that nobody has given a time.
        var unset: [ProtocolStep] = []
        var notBefore: Date?
        /// The timer of the step in hand, if it was started and is still on the board.
        var timer: TimerRun.ID?
        var materials: [Material] = []
        /// Empty if it is done, or does not fit.
        var placed: [DayPlanner.Placed] = []

        var isUnderWay: Bool { if case .underWay = state { true } else { false } }
    }

    struct Task: Identifiable, Hashable {
        let id: UUID
        let words: String
        let seconds: Int
        /// Nobody said how long, so it is an estimate.
        let isAbout: Bool
        var isToDo = false
        /// An open to-do that nobody asked for today. It fills a free moment if there is one.
        var isExtra = false
        var notBefore: Date?
        var after: UUID?
        var placed: DayPlanner.Placed?
    }

    struct Day: Hashable {
        /// What the seconds in the plan count from.
        let start: Date
        let rows: [Row]
        var tasks: [Task] = []
        let plan: DayPlanner.Plan
        /// Those left out too.
        var meetings: [PlanMeeting] = []

        func date(_ seconds: Int) -> Date { start.addingTimeInterval(Double(seconds)) }
        /// What somebody wants done today and does not fit.
        var left: [UUID] {
            let extra = Set(tasks.filter(\.isExtra).map(\.id))
            return plan.left.filter { !extra.contains($0) }
        }
        func name(_ id: UUID) -> String? { rows.first { $0.id == id }?.name ?? tasks.first { $0.id == id }?.words }
    }

    /// Today's protocols, without any times. A run under way counts, wherever it was started.
    var rows: [Row] {
        let plan = plan
        let planned = plan.items.filter { $0.day == nil || desk.underWay(of: $0.id) != nil }
        var seen = Set(planned.map(\.id))
        let others = desk.underWay.map(\.run.protocolID).filter { seen.insert($0).inserted }
        return (planned + others.map { .init(protocolID: $0) }).compactMap { row($0, in: plan) }
    }

    /// The protocols that were put off until tomorrow.
    var tomorrow: [Row] {
        let plan = plan
        return plan.items.filter { $0.day == nextDay }.compactMap { item in
            var item = item
            item.day = nil
            return desk.underWay(of: item.id) == nil ? row(item, in: plan) : nil
        }
    }

    /// The first moment of tomorrow.
    var nextDay: Date {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now())
        return calendar.date(byAdding: .day, value: 1, to: today) ?? today.addingTimeInterval(86400)
    }

    /// How long a step took before, in minutes. Nil until there are a few finished runs to go by.
    func usualTime(_ step: ProtocolStep, in protocolID: UUID) -> ClosedRange<Int>? {
        UsualTime.minutes(for: step, in: desk.finished(of: protocolID).map(\.run))
    }

    func timing(_ step: ProtocolStep, in protocolID: UUID) -> DayPlan.Timing {
        plan.timing(step, usual: usualTime(step, in: protocolID))
    }

    /// Protocols that can be picked: the ones with steps.
    var choices: [SavedProtocol] { library.items.filter { !$0.content.steps.isEmpty }.byName }

    /// Nil if the protocol is gone and nothing was started.
    private func row(_ item: DayPlan.Item, in plan: DayPlan) -> Row? {
        // One started from the Protocols tab counts too.
        let run = desk.underWay(of: item.protocolID) ?? item.run.flatMap { desk[$0] }
        if let run {
            let left = run.run.isEnded ? [] : run.run.steps.filter { !$0.isSettled }.map(\.step)
            return Row(
                id: item.id, name: run.name, state: run.run.isEnded ? .done : .underWay(run.id), steps: left,
                unset: unset(left, item.id, plan), timer: timer(run)?.id, materials: run.run.original.materials)
        }
        guard let saved = library[item.protocolID] else { return nil }
        let steps = saved.content.steps
        return Row(
            id: item.id, name: saved.content.name, state: .waiting, steps: steps, unset: unset(steps, item.id, plan),
            notBefore: item.notBefore, materials: saved.content.materials)
    }

    private func unset(_ steps: [ProtocolStep], _ id: UUID, _ plan: DayPlan) -> [ProtocolStep] {
        // Only a wait can be open, so most steps need no look at old runs.
        steps.filter { plan.timing($0).source == .unset && usualTime($0, in: id) == nil }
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

    /// Starts a protocol, or goes back to it. Returns the run to follow.
    func start(_ id: UUID) throws -> UUID? {
        if let open = desk.underWay(of: id) { return open.id }
        guard let saved = library[id] else { return nil }
        let run = try desk.start(saved)
        change { plan in
            if !plan.items.contains(where: { $0.id == id }) { plan.items.append(.init(protocolID: id)) }
            guard let index = plan.items.firstIndex(where: { $0.id == id }) else { return }
            (plan.items[index].run, plan.items[index].day) = (run, nil)
        }
        return run
    }
}

/// What the plan needs from the timers. `TimerBoard` is the real one.
@MainActor protocol TimerLooking: AnyObject {
    func timer(_ id: TimerRun.ID) -> TimerRun?
}
