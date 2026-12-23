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
        /// A protocol is in a plan once.
        var id: UUID { protocolID }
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

    /// Moves an item one place earlier or later in line for a time.
    mutating func shift(_ id: Item.ID, by places: Int) {
        guard let index = items.firstIndex(where: { $0.id == id }), items.indices.contains(index + places) else { return }
        items.swapAt(index, index + places)
    }

    /// A plan from an earlier day becomes today's. The protocols stay, and times that have passed go.
    mutating func roll(to now: Date, calendar: Calendar = .current) {
        guard startsAt < calendar.startOfDay(for: now) else { return }
        startsAt = now
        prep = nil
        for index in items.indices {
            items[index].notBefore = nil
            items[index].run = nil
        }
    }

    /// How far the plan runs past the time to leave. Nil if it does not, or if none is set.
    func pastLeaving(from start: Date, to end: Date, calendar: Calendar = .current) -> Int? {
        guard let leave, end > start,
            let time = calendar.date(bySettingHour: leave / 60, minute: leave % 60, second: 0, of: start), end > time
        else { return nil }
        return Int(end.timeIntervalSince(max(time, start)).rounded(.up))
    }

    // MARK: Times

    /// What is known about how long a step takes.
    struct Timing: Hashable, Sendable {
        /// Nil has to be asked.
        var seconds: Int?
        var isHandsOn: Bool
        /// True if the time comes from the protocol, and is changed there.
        var isWritten: Bool
    }

    /// A time written in the protocol counts as waiting and a step without one as hands-on, until
    /// the person says otherwise. How long a step without a time takes is never guessed.
    func timing(_ step: ProtocolStep) -> Timing {
        let answer = answers[step.id].flatMap { $0.step == step.name ? $0 : nil }
        let written = step.timer?.wholeSeconds
        return Timing(
            seconds: written ?? answer?.seconds, isHandsOn: answer?.isHandsOn ?? (step.timer == nil),
            isWritten: written != nil)
    }

    func missing(_ steps: [ProtocolStep]) -> [ProtocolStep] { steps.filter { timing($0).seconds == nil } }

    /// Nil if a time is missing. `firstLeft` is what is left of a first step already under way.
    func blocks(_ steps: [ProtocolStep], firstLeft: Int? = nil) -> [DayPlanner.Block]? {
        var blocks: [DayPlanner.Block] = []
        for (index, step) in steps.enumerated() {
            let timing = timing(step)
            guard let seconds = index == 0 ? firstLeft ?? timing.seconds : timing.seconds else { return nil }
            blocks.append(.init(step: step.id, name: step.name, seconds: seconds, isHandsOn: timing.isHandsOn))
        }
        return blocks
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
