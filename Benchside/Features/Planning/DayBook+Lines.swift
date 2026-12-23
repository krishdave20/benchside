import Foundation

extension DayBook {
    /// The day as one list, with all a screen or a voice needs to say it.
    struct Look: Hashable {
        let day: Day
        let lines: [DayLine]
        let prep: PrepPlanner.Plan
        var reminders: [ReminderList.Alert] = []
        var timers: [TimerRun] = []
        /// Things to take out of the freezer, by protocol.
        var thaws: [UUID: [String]] = [:]
        /// Protocols of tomorrow, which some of the thawing is for.
        var forTomorrow: [Row] = []
        /// How many seconds behind.
        var late: Int?
        var toDosLeft = 0

        func name(_ id: UUID) -> String { day.name(id) ?? forTomorrow.first { $0.id == id }?.name ?? "" }
    }

    func look(at date: Date, leads: ReadyLeads = .saved()) -> Look {
        let day = day(at: date)
        let calendar = Calendar.current
        let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date)) ?? .distantFuture
        func seconds(_ date: Date) -> Int { Int(date.timeIntervalSince(day.start).rounded()) }

        let prep = prep(day, at: date, leads: leads)
        // For the step after the one in hand, which nobody can time, the moment is now.
        let ready = prep.untimed.filter { $0.after?.isInHand == true }
        let reminders = sources.reminders(date).filter { $0.at < midnight }
        // The timer of a step is in the line of that step.
        let own = Set(day.rows.compactMap(\.timer))
        let timers = sources.timers().runs.filter { !own.contains($0.id) && $0.phase(at: date) == .running }
        let (thaws, moments) = thaws(day, at: date, seconds: seconds)
        let lines = DayLines(
            plan: day.plan, tasks: Set(day.tasks.map(\.id)), underWay: Set(day.rows.filter(\.isUnderWay).map(\.id)),
            meetings: day.meetings.filter { !$0.isLeftOut }.map { ($0.id, $0.range(from: day.start)) },
            prep: prep.groups.compactMap { group in group.first.map { ($0.at, group.map(\.need)) } } + (ready.isEmpty ? [] : [(0, ready)]),
            thaws: moments, reminders: reminders.map { .init(id: $0.reminder, at: seconds($0.at)) },
            timers: timers.compactMap { run in run.nextNeed(at: date).map { .init(id: run.id, at: seconds($0)) } },
            leave: plan.leaving(on: day.start).map(seconds), end: seconds(midnight)
        ).all
        return Look(
            day: day, lines: lines, prep: prep, reminders: reminders, timers: timers, thaws: thaws, forTomorrow: tomorrow,
            late: plan.late(starts(day)), toDosLeft: toDosLeft(day))
    }

    // MARK: Thawing

    private static func thawKey(_ id: UUID) -> String { "thaw|\(id.uuidString)" }

    /// What was marked as frozen: for today's protocols now, and for tomorrow's this evening.
    private func thaws(_ day: Day, at date: Date, seconds: (Date) -> Int) -> ([UUID: [String]], [DayLine.Moment]) {
        let list = sources.thaws()
        guard list.isOn else { return ([:], []) }
        var (names, moments): ([UUID: [String]], [DayLine.Moment]) = ([:], [])
        func add(_ row: Row, _ at: Int) {
            let planned = ThawList.Planned(id: row.id, materials: row.materials)
            let things = list.items(for: row.id).compactMap(planned.name)
            guard !things.isEmpty, plan.prep?[Self.thawKey(row.id)]?.isSettled != true else { return }
            names[row.id] = things
            moments.append(.init(id: row.id, at: at))
        }
        for row in day.rows where row.state == .waiting && !row.placed.isEmpty { add(row, 0) }
        if let evening = list.evening(before: nextDay) { for row in tomorrow { add(row, max(0, seconds(max(evening, date)))) } }
        return (names, moments)
    }

    /// It is out of the freezer. Returns how to put the line back.
    func settleThaw(_ id: UUID) -> @MainActor () -> Void {
        let old = plan.prep?[Self.thawKey(id)]
        change { $0.prep = ($0.prep ?? [:]).merging([Self.thawKey(id): .init(isSettled: true)]) { $1 } }
        return { self.change { $0.prep?[Self.thawKey(id)] = old } }
    }

    // MARK: Running late

    /// When each thing that somebody asked for begins.
    private func starts(_ day: Day) -> [UUID: Date] {
        let rows = day.rows.filter { $0.state == .waiting }.compactMap { row in row.placed.first.map { (row.id, day.date($0.start)) } }
        let tasks = day.tasks.filter { !$0.isExtra }.compactMap { task in task.placed.map { (task.id, day.date($0.start)) } }
        return Dictionary(rows + tasks) { first, _ in first }
    }

    /// Call when the day is shown or said, so the next look knows what was promised.
    func remember(_ day: Day) {
        let isDone = plan.tasks?.contains { $0.doneAt != nil } == true
        let hasBegun = isDone || day.rows.contains { $0.state != .waiting }
        let starts = starts(day)
        change { $0.expect(starts, hasBegun: hasBegun) }
    }

    /// The new times are fine.
    func acceptDelay() { change { $0.expected = nil } }

    // MARK: Earlier today

    struct Earlier: Identifiable, Hashable {
        enum Kind: Hashable { case task(isToDo: Bool), run }
        let id: UUID
        let words: String
        let at: Date
        let kind: Kind
    }

    /// What is done, the latest last.
    func earlier(at date: Date) -> [Earlier] {
        func isToday(_ other: Date) -> Bool { Calendar.current.isDate(other, inSameDayAs: date) }
        let tasks = (plan.tasks ?? []).compactMap { task in
            task.doneAt.map { Earlier(id: task.id, words: task.words, at: $0, kind: .task(isToDo: false)) }
        }
        let toDos = sources.doneToDos().compactMap { toDo in
            toDo.doneAt.map { Earlier(id: toDo.id, words: toDo.words, at: $0, kind: .task(isToDo: true)) }
        }
        let runs = desk.everyRun.compactMap { run in run.run.endedAt.map { Earlier(id: run.id, words: run.name, at: $0, kind: .run) } }
        return (tasks + toDos + runs).filter { isToday($0.at) }.sorted { $0.at < $1.at }
    }

    // MARK: What to offer

    /// Not in the plan yet, and likely today.
    var likely: [SavedProtocol] {
        let planned = Set(plan.items.map(\.id)).union(rows.map(\.id))
        let choices = choices
        let today = desk.everyRun.filter { Calendar.current.isDate($0.run.startedAt, inSameDayAs: now()) }.map(\.run.protocolID)
        let kept = sources.pinned() + choices.filter(\.isFavorite).map(\.id)
        let known = Set(choices.map(\.id))
        let runs = desk.everyRun.filter { known.contains($0.run.protocolID) }
        return LikelyToday.find(
            runs: runs.map { .init(protocolID: $0.run.protocolID, startedAt: $0.run.startedAt) }, keptAtHand: kept.filter(known.contains),
            leavingOut: planned.union(today), now: now()
        ).compactMap { library[$0] }
    }

    /// What the protocols still to do have in common.
    func sharedWork(_ day: Day) -> [SharedWork] {
        SharedWork.find(in: day.rows.filter { $0.state != .done }.map {
            .init(id: $0.id, materials: $0.materials, steps: $0.steps.map(\.name))
        })
    }
}
