import Foundation

/// What someone wants to get done in a day. The times are worked out from this each time it is
/// shown, so a late start moves everything after it.
struct DayPlan: Hashable, Codable, Sendable {
    struct Item: Identifiable, Hashable, Codable, Sendable {
        let protocolID: UUID
        /// Set if the person moved it.
        var notBefore: Date?
        /// The run started from this plan.
        var run: ProtocolRun.ID?
        /// Begins once this other thing in the plan is over.
        var after: UUID?
        /// The first moment of a later day, if it was put off. Nil is today.
        var day: Date?
        /// A protocol is in a plan once.
        var id: UUID { protocolID }
    }

    /// Something to do that is not a protocol.
    struct Task: Identifiable, Hashable, Codable, Sendable {
        /// The ID of the to-do, if it is one.
        let id: UUID
        var words: String
        /// Nil if nobody said, and then `usualMinutes` stands in for it, marked as an estimate.
        var minutes: Int?
        var notBefore: Date?
        var after: UUID?
        var day: Date?
        var isToDo = false
        /// For one that is not a to-do. A to-do keeps this itself.
        var doneAt: Date?

        static let usualMinutes = 15
        var seconds: Int { max(1, minutes ?? Self.usualMinutes) * 60 }
    }

    /// A time of day, so it holds for whichever day is planned.
    struct Lunch: Hashable, Codable, Sendable {
        /// Minutes after midnight.
        var start: Int
        var minutes: Int
    }

    /// How a person answered for one step.
    struct Answer: Hashable, Codable, Sendable {
        /// What the step said then. If it says something else now, the answer no longer counts.
        let step: String
        /// Nil if the step has a time of its own.
        var seconds: Int?
        var isHandsOn: Bool
    }

    /// What someone said about one thing to get ready.
    struct PrepAnswer: Hashable, Codable, Sendable {
        /// Nil keeps the suggested time.
        var at: Date?
        /// Ready, or not needed.
        var isSettled = false
    }

    var startsAt: Date
    /// When they want to be gone, in minutes after midnight. Optional, like everything added since the
    /// first version, so a plan saved before it still reads.
    var leave: Int?
    /// By `PrepPlanner.Need.id`. For this day only.
    var prep: [String: PrepAnswer]?
    var lunch: Lunch? = Lunch(start: 12 * 60, minutes: 30)
    var items: [Item] = []
    /// Also the to-dos that somebody gave a time or put off.
    var tasks: [Task]?
    /// Set by dragging. What is not in it comes after what is.
    var order: [UUID]?
    /// When things were to begin, to tell how late the day runs.
    var expected: [UUID: Date]?
    /// By step, and kept from day to day, so nobody is asked twice.
    var answers: [UUID: Answer] = [:]

    init(startsAt: Date) { self.startsAt = startsAt }

    // MARK: Changing

    mutating func toggle(_ protocolID: UUID) {
        if items.contains(where: { $0.id == protocolID }) {
            items.removeAll { $0.id == protocolID }
        } else {
            items.append(Item(protocolID: protocolID))
        }
    }

    /// A plan from an earlier day becomes today's. What was begun or done goes, what was put off until
    /// now comes back, and the rest stays without its old times.
    mutating func roll(to now: Date, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) else { return }
        if startsAt >= tomorrow {
            // Before there was a tomorrow, people planned one by moving the start of the whole plan.
            let day = calendar.startOfDay(for: startsAt)
            for index in items.indices where items[index].day == nil { items[index].day = day }
            startsAt = now
        }
        guard startsAt < today else { return }
        startsAt = now
        (prep, expected, order) = (nil, nil, nil)
        items.removeAll { $0.run != nil && $0.day == nil }
        for index in items.indices where (items[index].day ?? today) <= today {
            // A time set for this day still counts. One from a day gone by does not.
            if let time = items[index].notBefore, time < today { items[index].notBefore = nil }
            items[index].day = nil
        }
        var left = (tasks ?? []).filter { $0.doneAt == nil }
        for index in left.indices where (left[index].day ?? today) <= today {
            if let time = left[index].notBefore, time < today { left[index].notBefore = nil }
            left[index].day = nil
        }
        tasks = left.isEmpty ? nil : left
    }

    // MARK: One thing in the plan

    /// When something may begin. A protocol and a task both have these.
    struct When: Hashable, Sendable {
        var notBefore: Date?
        var after: UUID?
        var day: Date?
    }

    func when(_ id: UUID) -> When? {
        if let item = items.first(where: { $0.id == id }) { return When(notBefore: item.notBefore, after: item.after, day: item.day) }
        return tasks?.first { $0.id == id }.map { When(notBefore: $0.notBefore, after: $0.after, day: $0.day) }
    }

    /// Does nothing if there is no such thing.
    mutating func place(_ id: UUID, _ edit: (inout When) -> Void) {
        guard var when = when(id) else { return }
        edit(&when)
        if let index = items.firstIndex(where: { $0.id == id }) {
            (items[index].notBefore, items[index].after, items[index].day) = (when.notBefore, when.after, when.day)
        } else if var task = tasks?.first(where: { $0.id == id }) {
            (task.notBefore, task.after, task.day) = (when.notBefore, when.after, when.day)
            put(task)
        }
    }

    /// Changes a task, or adds it.
    mutating func put(_ task: Task) {
        var all = tasks ?? []
        if let index = all.firstIndex(where: { $0.id == task.id }) { all[index] = task } else { all.append(task) }
        tasks = all
    }

    mutating func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
        tasks?.removeAll { $0.id == id }
        if tasks?.isEmpty == true { tasks = nil }
    }

    // MARK: Times of day

    /// When the day has to be over, in seconds after `start`: the time to leave, or midnight if none is
    /// set or it has passed.
    func hours(from start: Date, calendar: Calendar = .current) -> DayPlanner.Hours {
        let next = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: start)) ?? start.addingTimeInterval(86400)
        let dawn = calendar.date(bySettingHour: 6, minute: 0, second: 0, of: next) ?? next
        func seconds(_ date: Date) -> Int { Int(date.timeIntervalSince(start).rounded()) }
        return DayPlanner.Hours(end: leaving(on: start, calendar: calendar).map(seconds) ?? seconds(next), dawn: seconds(dawn))
    }

    /// Nil if none is set, or if it is over.
    func leaving(on date: Date, calendar: Calendar = .current) -> Date? {
        guard let leave,
            let time = calendar.date(bySettingHour: leave / 60, minute: leave % 60, second: 0, of: date), time > date
        else { return nil }
        return time
    }

    /// Lunch on the day of `start`, in seconds after `start`. Nil once it is over.
    func lunch(from start: Date, calendar: Calendar = .current) -> Range<Int>? {
        guard let lunch, lunch.minutes > 0,
            // Asking the calendar keeps the clock time right on the day the clocks change.
            let begins = calendar.date(bySettingHour: lunch.start / 60, minute: lunch.start % 60, second: 0, of: start)
        else { return nil }
        let from = Int(begins.timeIntervalSince(start).rounded())
        let to = from + lunch.minutes * 60
        return to > 0 ? max(0, from)..<to : nil
    }
}

extension TimerProgram {
    /// How long the program takes, not counting a hold at the very end. Nil if someone has to end
    /// a hold before that, since nobody can say how long it is. A machine that heats and cools
    /// takes longer than this.
    var wholeSeconds: Int? {
        var total = 0.0
        for (index, stage) in stages.enumerated() {
            for (place, step) in stage.steps.enumerated() {
                if let duration = step.duration {
                    total += duration.value(in: .seconds) * Double(stage.repeats)
                } else {
                    let isAtTheEnd = index == stages.count - 1 && place == stage.steps.count - 1 && stage.repeats == 1
                    guard isAtTheEnd, total > 0 else { return nil }
                }
            }
        }
        return Int(total.rounded(.up))
    }
}
