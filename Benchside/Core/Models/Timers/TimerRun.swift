import Foundation

/// One timer that has been started: a program, and where it stands.
///
/// There is no clock in here. Every question takes the date to answer for, so a run is still
/// right after the app has been suspended, and tests can ask about any moment.
struct TimerRun: Identifiable, Hashable, Codable, Sendable {
    enum Problem: Error, Equatable {
        case noSteps, badDuration, badRepeats, tooLong
    }

    enum Phase: Hashable, Sendable {
        case running, paused
        /// On a step with no set time, waiting for someone.
        case holding
        case finished
    }

    /// One step of the program, in one cycle. Stage and step count from 0, cycle from 1.
    struct Place: Hashable, Sendable {
        var stage: Int
        var stepInStage: Int
        var cycle: Int
        var cycles: Int
        var step: TimerProgram.Step
    }

    /// The app's own limit, to refuse a misheard number of cycles. A program is written out
    /// step by step, so its length costs memory.
    static let mostSteps = 10_000

    let id: UUID
    var name: String?
    let program: TimerProgram

    /// The run was `elapsed` seconds into place number `index` at `anchor`. Everything else
    /// follows from these. An index one past the last place means finished.
    var index = 0
    var elapsed: TimeInterval = 0
    var anchor: Date
    var isPaused = false

    init(id: UUID = UUID(), name: String? = nil, program: TimerProgram, start: Date) throws {
        try Self.check(program)
        self.id = id
        self.name = name
        self.program = program
        anchor = start
    }

    init(id: UUID = UUID(), name: String? = nil, duration: TimeSpan, start: Date) throws {
        let step = TimerProgram.Step(name: name, duration: duration)
        try self.init(
            id: id, name: name, program: TimerProgram(stages: [.init(steps: [step], repeats: 1)]), start: start)
    }

    /// Checked again when read back, since a damaged file would otherwise crash the app.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        name = try values.decodeIfPresent(String.self, forKey: .name)
        program = try values.decode(TimerProgram.self, forKey: .program)
        index = try values.decode(Int.self, forKey: .index)
        elapsed = try values.decode(TimeInterval.self, forKey: .elapsed)
        anchor = try values.decode(Date.self, forKey: .anchor)
        isPaused = try values.decode(Bool.self, forKey: .isPaused)
        let count = try Self.check(program)
        guard (0...count).contains(index), elapsed >= 0 else {
            throw DecodingError.dataCorruptedError(forKey: .index, in: values, debugDescription: "not in the program")
        }
    }

    /// Returns the number of steps with cycles written out.
    @discardableResult private static func check(_ program: TimerProgram) throws -> Int {
        var count = 0
        for stage in program.stages {
            guard stage.repeats > 0 else { throw Problem.badRepeats }
            let (steps, overflow) = stage.steps.count.multipliedReportingOverflow(by: stage.repeats)
            guard !overflow, steps <= mostSteps - count else { throw Problem.tooLong }
            count += steps
            for case let duration? in stage.steps.map(\.duration) {
                guard duration.baseValue > 0, duration.baseValue.isFinite else { throw Problem.badDuration }
            }
        }
        guard count > 0 else { throw Problem.noSteps }
        return count
    }

    // MARK: Questions

    func phase(at date: Date) -> Phase {
        let places = places
        let now = position(at: date, in: places)
        guard places.indices.contains(now.index) else { return .finished }
        if isPaused { return .paused }
        return places[now.index].seconds == nil ? .holding : .running
    }

    /// The current step and cycle. Nil once finished.
    func place(at date: Date) -> Place? {
        let places = places
        let now = position(at: date, in: places)
        return places.indices.contains(now.index) ? places[now.index] : nil
    }

    /// Nil on a step with no set time, and once finished.
    func timeLeftInStep(at date: Date) -> TimeSpan? {
        let places = places
        let now = position(at: date, in: places)
        guard places.indices.contains(now.index), let seconds = places[now.index].seconds else { return nil }
        return TimeSpan(max(0, seconds - now.elapsed), .seconds)
    }

    /// When the timed steps end, not counting a hold at the very end. Nil if someone has to
    /// end a hold before that. While paused, this is the finish if it resumed at `date`.
    func estimatedFinish(at date: Date) -> Date? {
        let places = places
        guard let last = places.lastIndex(where: { $0.seconds != nil }) else { return nil }
        let now = position(at: date, in: places)
        var seconds = -now.elapsed
        for place in places[min(now.index, last + 1)..<(last + 1)] {
            guard let step = place.seconds else { return nil }
            seconds += step
        }
        return max(date, anchor).addingTimeInterval(seconds)
    }

    /// A machine takes time to change temperature, and the app cannot know how long.
    var finishIsEstimate: Bool {
        program.stages.contains { $0.steps.contains { $0.temperature != nil } }
    }

    // MARK: Working it out

    /// Every step in order, with cycles written out.
    var places: [Place] {
        program.stages.enumerated().flatMap { stageIndex, stage in
            (0..<max(0, stage.repeats)).flatMap { cycle in
                stage.steps.enumerated().map { stepIndex, step in
                    Place(stage: stageIndex, stepInStage: stepIndex, cycle: cycle + 1, cycles: stage.repeats, step: step)
                }
            }
        }
    }

    /// Walks forward from the anchor. A date before the anchor reads as the anchor.
    func position(at date: Date, in places: [Place]) -> (index: Int, elapsed: TimeInterval) {
        var index = index
        var elapsed = elapsed
        if !isPaused { elapsed += max(0, date.timeIntervalSince(anchor)) }
        // A date is a floating point number, so a step can look a hair short of its end at the
        // very moment its alert fires. A millisecond covers that.
        while places.indices.contains(index), let seconds = places[index].seconds, elapsed >= seconds - 0.001 {
            elapsed = max(0, elapsed - seconds)
            index += 1
        }
        return (index, elapsed)
    }
}

extension TimerRun.Place {
    /// Nil for a hold.
    var seconds: TimeInterval? { step.duration?.value(in: .seconds) }
    var isInCycle: Bool { cycles > 1 }
    var startsCycle: Bool { isInCycle && stepInStage == 0 }
}
