import Foundation

extension DayBook {
    /// No more open to-dos than this are put in a day by themselves. The list of all of them is one tap away.
    private static let mostExtras = 5

    /// The whole day as it looks at `date`. Nothing that has not begun is planned in the past, so a
    /// late start moves the rest by itself.
    func day(at date: Date) -> Day { make(plan, at: date) }

    /// What is in the way of something that does not fit, turned into one thing to do about it.
    enum Fix: Hashable {
        /// Begin the whole day now, and not at the time that was set.
        case startNow
        /// Begin this one here, and not later as asked.
        case start(Date)
        case tomorrow
    }

    func fix(for id: UUID, in day: Day, at date: Date) -> Fix {
        func helps(_ edit: (inout DayPlan) -> Void) -> Day? {
            var plan = plan
            edit(&plan)
            let new = make(plan, at: date)
            return new.left.contains(id) || !Set(new.left).isSubset(of: day.left) ? nil : new
        }
        if day.start > date, helps({ $0.startsAt = date }) != nil { return .startNow }
        if plan.when(id)?.notBefore != nil, let new = helps({ $0.place(id) { $0.notBefore = nil } }),
            let first = new.plan.blocks(of: id).first
        { return .start(new.date(first.start)) }
        return .tomorrow
    }

    /// Puts one right behind another by swapping places, so what is in between moves up. Nil if that is not
    /// where it would end up, or if it pushes something out of the day.
    func behind(_ id: UUID, _ placed: DayPlanner.Placed, in day: Day) -> [UUID]? {
        let starts = Dictionary(day.plan.placed.map { ($0.job, $0.start) }, uniquingKeysWith: min)
        var order = (day.rows.map(\.id) + day.tasks.map(\.id)).filter { $0 != id }
        order = order.enumerated().sorted {
            (starts[$0.element] ?? .max, $0.offset) < (starts[$1.element] ?? .max, $1.offset)
        }.map(\.element)
        guard let index = order.firstIndex(of: placed.job) else { return nil }
        order.insert(id, at: index + 1)
        var plan = plan
        plan.order = order
        plan.place(id) { $0 = .init() }
        let new = make(plan, at: now())
        guard let start = new.plan.blocks(of: id).first?.start,
            let other = new.plan.blocks(of: placed.job).first(where: { $0.block.step == placed.block.step }),
            start >= other.end, start <= placed.end, Set(new.left).isSubset(of: day.left)
        else { return nil }
        return order
    }

    private func make(_ plan: DayPlan, at date: Date) -> Day {
        // Whole minutes, so the times on screen do not flicker.
        let minute = Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 60).rounded(.down) * 60)
        let (rows, tasks) = (rows, tasks(plan))
        let start = rows.contains(where: \.isUnderWay) ? minute : max(minute, plan.startsAt)
        // One that is not under way waits for the start of the day, even if another began early.
        func earliest(_ notBefore: Date?) -> Int {
            max(0, Int(max(notBefore ?? .distantPast, plan.startsAt).timeIntervalSince(start).rounded(.up)))
        }
        var jobs = rows.filter { $0.state != .done }.map { row -> DayPlanner.Job in
            var firstLeft: Int?
            if case .underWay(let run) = row.state { firstLeft = timeLeft(run, at: date) }
            let blocks = plan.blocks(row.steps, firstLeft: firstLeft) { step in
                // Written and said times win, so old runs are only read for the rest.
                plan.timing(step).isAbout || plan.timing(step).seconds == nil ? usualTime(step, in: row.id) : nil
            }
            return .init(
                id: row.id, blocks: blocks, earliest: earliest(plan.when(row.id)?.notBefore), isUnderWay: row.isUnderWay,
                after: plan.when(row.id)?.after)
        }
        jobs += tasks.map { task in
            let block = DayPlanner.Block(step: task.id, name: task.words, seconds: task.seconds, isHandsOn: true, isAbout: task.isAbout)
            return .init(id: task.id, blocks: [block], earliest: earliest(task.notBefore), after: task.after)
        }
        if let order = plan.order {
            let place = Dictionary(order.enumerated().map { ($1, $0) }) { first, _ in first }
            jobs = jobs.enumerated().sorted {
                (place[$0.element.id] ?? .max, $0.offset) < (place[$1.element.id] ?? .max, $1.offset)
            }.map(\.element)
        }
        let meetings = Self.meetings(sources.meetings(), from: start, rows: rows)
        let made = DayPlanner.plan(
            jobs, lunch: plan.lunch(from: start), meetings: .init(meetings, from: start), hours: plan.hours(from: start))
        return Day(
            start: start,
            rows: rows.map { row in
                var row = row
                row.placed = made.blocks(of: row.id)
                return row
            },
            tasks: tasks.map { task in
                var task = task
                task.placed = made.blocks(of: task.id).first
                return task
            }, plan: made, meetings: meetings)
    }

    // MARK: Tasks

    /// Today's, with the open to-dos after what somebody asked for.
    private func tasks(_ plan: DayPlan) -> [Task] {
        let open = sources.toDos()
        let words = Dictionary(open.map { ($0.id, $0.words) }) { first, _ in first }
        let stored = plan.tasks ?? []
        let asked = stored.compactMap { task -> Task? in
            // A to-do that was ticked or deleted elsewhere is gone from here too.
            guard task.day == nil, task.doneAt == nil, let name = task.isToDo ? words[task.id] : task.words else { return nil }
            return Task(
                id: task.id, words: name, seconds: task.seconds, isAbout: task.minutes == nil, isToDo: task.isToDo,
                notBefore: task.notBefore, after: task.after)
        }
        let known = Set(stored.map(\.id))
        let extra = open.filter { !known.contains($0.id) }.prefix(Self.mostExtras).map { toDo in
            Task(id: toDo.id, words: toDo.words, seconds: DayPlan.Task.usualMinutes * 60, isAbout: true, isToDo: true, isExtra: true)
        }
        return asked + extra
    }

    /// Open to-dos that the day has no place for. They are counted and not listed.
    func toDosLeft(_ day: Day) -> Int {
        let shown = Set(day.tasks.filter { !day.plan.left.contains($0.id) || !$0.isExtra }.map(\.id))
        let later = Set((plan.tasks ?? []).filter { $0.day != nil }.map(\.id))
        return sources.toDos().count { !shown.contains($0.id) && !later.contains($0.id) }
    }
}
