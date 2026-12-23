import Foundation

extension DayBook {
    /// What to get ready today, and when. Worked out again each time, so if something runs late the
    /// times move with it.
    func prep(_ day: Day, at date: Date, leads: ReadyLeads = .saved()) -> PrepPlanner.Plan {
        var busy = day.plan.placed.filter { $0.block.isHandsOn && $0.block.seconds > 0 }
            .map { PrepPlanner.Busy(range: $0.start..<$0.end, what: .work($0.block.name)) }
        if let lunch = day.plan.lunch, !lunch.isEmpty { busy.append(.init(range: lunch, what: .lunch)) }
        busy += day.meetings.filter { !$0.isLeftOut }.map { .init(range: $0.range(from: day.start), what: .meeting($0.title)) }
        return PrepPlanner.plan(day.rows.flatMap { needs($0, in: day, at: date, leads) }, around: busy)
    }

    private func needs(_ row: Row, in day: Day, at date: Date, _ leads: ReadyLeads) -> [PrepPlanner.Need] {
        guard !row.placed.isEmpty else { return [] }
        let run = run(of: row)
        let left = run?.run.steps.filter { !$0.isSettled } ?? []
        return row.steps.readyAhead.compactMap { ahead in
            let answer = plan.prep?[PrepPlanner.Need.id(row.id, ahead)]
            // The step in hand is past getting ready for.
            guard answer?.isSettled != true, run == nil || ahead.index > 0, run?.isReady(ahead.id) != true else { return nil }
            let before = row.steps[..<ahead.index]
            let untimed = before.lastIndex { timing($0, in: row.id).seconds == nil }
            return PrepPlanner.Need(
                job: row.id, ahead: ahead,
                number: left.indices.contains(ahead.index) ? run?.run.number(of: left[ahead.index]) ?? 0 : ahead.index + 1,
                step: untimed == nil ? times(ahead.index, of: row) : nil, lead: Int(leads.seconds(ahead.preparation.kind)),
                after: untimed.map { .init(name: row.steps[$0].name, isInHand: run != nil && $0 == 0) },
                moved: answer?.at.map { Int($0.timeIntervalSince(day.start)) })
        }
    }

    private func times(_ index: Int, of row: Row) -> Range<Int>? {
        row.placed.indices.contains(index) ? row.placed[index].start..<row.placed[index].end : nil
    }

    private func run(of row: Row) -> FollowedRun? {
        if case .underWay(let id) = row.state { desk[id] } else { nil }
    }

    // MARK: Answering

    /// Takes it off the list: it is ready, or not needed today. For a run under way the page that
    /// follows it is told too. Returns how to put it back.
    @discardableResult func settle(_ need: PrepPlanner.Need) -> @MainActor () -> Void {
        if let run = day(at: now()).rows.first(where: { $0.id == need.job }).flatMap(run) {
            desk.gotReady(run.id, need.ahead.id)
            return { [desk] in desk.gotReady(run.id, need.ahead.id, false) }
        }
        let old = plan.prep?[need.id]
        answer(need.id) { $0.isSettled = true }
        return { self.change { $0.prep?[need.id] = old } }
    }

    /// Nil goes back to the suggested time.
    func move(prep id: PrepPlanner.Need.ID, to date: Date?) { answer(id) { $0.at = date } }

    private func answer(_ id: String, _ edit: (inout DayPlan.PrepAnswer) -> Void) {
        change { plan in
            var all = plan.prep ?? [:]
            var answer = all[id] ?? .init()
            edit(&answer)
            all[id] = answer
            plan.prep = all
        }
    }
}
