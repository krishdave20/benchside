import Foundation

extension DayBook {
    typealias Undo = @MainActor () -> Void

    // MARK: Adding

    /// One line that was added, and what became of it.
    struct Added: Identifiable, Hashable {
        /// The protocol or the task.
        var id: UUID
        let entry: DayEntry
    }

    /// Reads one thing per line. Nothing is added yet.
    func read(_ text: String) -> DayEntryReader.Reading {
        let day = day(at: now())
        let parts = Calendar.current.dateComponents([.hour, .minute], from: now())
        return DayEntryReader(
            saved: choices.map { .init(id: $0.id, name: $0.content.name) },
            planned: day.rows.map { .init(id: $0.id, name: $0.name) } + day.tasks.map { .init(id: $0.id, name: $0.words) },
            meetings: day.shownMeetings.map { ($0.id, $0.title) }, now: (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        ).read(text)
    }

    /// Adds every line. One that could be a protocol or a task is a task until somebody says.
    func add(_ entries: [DayEntry]) -> (added: [Added], undo: Undo) {
        let day = day(at: now())
        var added: [Added] = []
        let undo = replan { plan in
            for entry in entries {
                let id: UUID
                if case .saved(let protocolID) = entry.what {
                    id = protocolID
                    if !plan.items.contains(where: { $0.id == id }) { plan.items.append(.init(protocolID: id)) }
                    // Done once today, and wanted again.
                    if let index = plan.items.firstIndex(where: { $0.id == id }), desk.underWay(of: id) == nil { plan.items[index].run = nil }
                    plan.place(id) { $0.day = nil }
                } else {
                    // The same words as an open to-do are that to-do.
                    let toDo = sources.toDos().first { DayEntryReader.isSame($0.words, entry.words) }
                    var task = plan.tasks?.first { $0.id == toDo?.id } ?? DayPlan.Task(id: toDo?.id ?? UUID(), words: entry.words)
                    task.isToDo = toDo != nil
                    task.day = nil
                    task.minutes = entry.length ?? task.minutes
                    plan.put(task)
                    id = task.id
                }
                added.append(Added(id: id, entry: entry))
            }
            for item in added { set(item, among: added, in: day, &plan) }
        }
        return (added, undo)
    }

    private func set(_ item: Added, among added: [Added], in day: Day, _ plan: inout DayPlan) {
        let entry = item.entry
        let first = entry.isTomorrow ? nextDay : Calendar.current.startOfDay(for: now())
        var notBefore = entry.minute.flatMap {
            Calendar.current.date(bySettingHour: $0 / 60, minute: $0 % 60, second: 0, of: first)
        }
        var after: UUID?
        switch entry.after {
        case .line(let index) where added.indices.contains(index): after = added[index].id
        case .planned(let id): after = id
        case .meeting(let id): notBefore = day.meetings.first { $0.id == id }?.end ?? notBefore
        case .lunch: notBefore = day.plan.lunch.map { day.date($0.upperBound) } ?? notBefore
        case .line, nil: break
        }
        guard notBefore != nil || after != nil || entry.isTomorrow else { return }
        plan.place(item.id) { when in
            when.notBefore = notBefore
            when.after = after == item.id ? nil : after
            when.day = entry.isTomorrow ? nextDay : nil
        }
    }

    /// Makes a task the protocol it was meant to be. Its time stays.
    @discardableResult func makeProtocol(_ id: UUID, _ protocolID: UUID) -> Undo {
        replan { plan in
            let when = plan.when(id)
            plan.remove(id)
            if !plan.items.contains(where: { $0.id == protocolID }) { plan.items.append(.init(protocolID: protocolID)) }
            if let when { plan.place(protocolID) { $0 = when } }
            plan.follow(id, with: protocolID)
        }
    }

    /// The other way round, for a line that only sounded like a protocol.
    @discardableResult func makeTask(_ id: UUID, words: String) -> UUID {
        let task = DayPlan.Task(id: UUID(), words: words)
        replan { plan in
            let when = plan.when(id)
            plan.remove(id)
            plan.put(task)
            if let when { plan.place(task.id) { $0 = when } }
            plan.follow(id, with: task.id)
        }
        return task.id
    }

    // MARK: Names

    /// Of anything in the plan, whichever day it is for.
    func name(_ id: UUID) -> String? {
        rows.first { $0.id == id }?.name ?? library[id]?.content.name ?? sources.toDos().first { $0.id == id }?.words
            ?? plan.tasks?.first { $0.id == id }?.words
    }

    var idsTomorrow: [UUID] {
        let plan = plan
        return tomorrow.map(\.id) + (plan.tasks ?? []).filter { $0.day == nextDay }.map(\.id)
    }
    var namesTomorrow: [String] { idsTomorrow.compactMap(name) }

    func canDrop(_ id: UUID) -> Bool { !sources.toDos().contains { $0.id == id } }

    // MARK: Moving

    /// Behind the next thing in the day, or an hour later if it is the last.
    func later(_ id: UUID) -> Undo {
        let day = day(at: now())
        let own = day.plan.blocks(of: id)
        let start = own.first?.start ?? 0
        let next = day.plan.placed.first { $0.job != id && $0.block.isHandsOn && $0.block.seconds > 0 && $0.start >= start }
        let last = next.map { next in day.plan.blocks(of: next.job).prefix { $0.block.isHandsOn || $0.end <= next.start }.last ?? next }
        if let last, let order = behind(id, last, in: day) { return move(id, order: order) { $0 = .init() } }
        let to = day.date(max(last?.end ?? 0, next == nil ? start + 3600 : start + 60))
        return move(id) { $0 = .init(notBefore: to) }
    }

    func putOff(_ id: UUID) -> Undo { move(id) { $0 = .init(day: self.nextDay) } }
    func bringBack(_ id: UUID) -> Undo { move(id) { $0.day = nil } }

    /// Only the plan forgets it. The protocol, and a run under way, stay.
    func drop(_ id: UUID) -> Undo { replan { $0.remove(id) } }

    /// Dragged to right after a line of the day, or to the very start.
    func move(_ id: UUID, below line: DayLine?, in day: Day) -> Undo {
        guard let line else {
            let others = (day.rows.map(\.id) + day.tasks.map(\.id)).filter { $0 != id }
            return move(id, order: [id] + others) { $0 = .init() }
        }
        let target: DayPlanner.Placed? =
            switch line.kind {
            case .work(_, let placed): placed.last
            case .task(let task): day.plan.blocks(of: task).first
            default: nil
            }
        if let target, let order = behind(id, target, in: day) { return move(id, order: order) { $0 = .init() } }
        // Into a wait, and not behind it.
        let isWait = if case .wait = line.kind { true } else { false }
        return move(id) { $0 = .init(notBefore: day.date(isWait ? line.start : line.end)) }
    }

    /// Changes when it is to begin. A to-do that was only filled in is asked for from now on.
    @discardableResult func move(_ id: UUID, order: [UUID]? = nil, _ edit: (inout DayPlan.When) -> Void) -> Undo {
        replan { plan in
            keep(id, in: &plan)
            if let order { plan.order = order }
            plan.place(id, edit)
        }
    }

    func setTask(_ id: UUID, words: String? = nil, minutes: Int? = nil) {
        replan { plan in
            keep(id, in: &plan)
            guard var task = plan.tasks?.first(where: { $0.id == id }) else { return }
            if let words = words?.nilIfBlank, !task.isToDo { task.words = words }
            task.minutes = minutes ?? task.minutes
            plan.put(task)
        }
    }

    private func keep(_ id: UUID, in plan: inout DayPlan) {
        guard plan.when(id) == nil else { return }
        if let toDo = sources.toDos().first(where: { $0.id == id }) {
            plan.put(.init(id: id, words: toDo.words, isToDo: true))
        } else if desk.underWay(of: id) == nil, library[id] != nil {
            plan.items.append(.init(protocolID: id))
        }
    }

    // MARK: Ticking off

    /// A to-do is ticked in My week, where it lives.
    @discardableResult func setDone(_ id: UUID, _ isDone: Bool) -> Undo {
        let isToDo = plan.tasks?.first { $0.id == id }?.isToDo ?? true
        if isToDo {
            sources.setDone(id, isDone)
            return { self.sources.setDone(id, !isDone) }
        }
        func set(_ isDone: Bool) {
            let date = now()
            change { plan in
                guard var task = plan.tasks?.first(where: { $0.id == id }) else { return }
                task.doneAt = isDone ? date : nil
                plan.put(task)
            }
        }
        set(isDone)
        return { set(!isDone) }
    }

    /// Starts the timer of a wait. False if that wait is not the step in hand, or has no timer.
    @discardableResult func startTimer(_ id: UUID) -> Bool {
        guard let run = desk.underWay(of: id) else { return false }
        try? desk.startTimer(run.id)
        return rows.first { $0.id == id }?.timer != nil
    }
}

private extension DayPlan {
    /// Whatever waited for one thing waits for the one in its place.
    mutating func follow(_ old: UUID, with new: UUID) {
        for index in items.indices where items[index].after == old { items[index].after = new }
        for index in (tasks ?? []).indices where tasks?[index].after == old { tasks?[index].after = new }
    }
}
