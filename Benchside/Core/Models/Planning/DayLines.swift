import Foundation

/// One line of the day, in seconds after the start of the plan.
struct DayLine: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        /// Steps of a protocol that follow each other, with the short waits between them.
        case work(UUID, [DayPlanner.Placed])
        /// A wait long enough to do something else in, or one without a time.
        case wait(UUID, DayPlanner.Placed)
        case task(UUID)
        case meeting(String)
        case lunch
        case prep([PrepPlanner.Need])
        /// Take it out of the freezer, for this protocol.
        case thaw(UUID)
        case reminder(UUID)
        case timer(UUID)
        case leave
    }

    let id: String
    let kind: Kind
    let start: Int
    var end: Int
    /// A time in it, or before it, is an estimate.
    var isAbout = false
    /// A wait before it has no time, so this is the earliest it can be.
    var isOpen = false
    /// It happens while this waits. The step of that wait.
    var during: UUID?
    var isUnset: Bool { if case .wait(_, let placed) = kind { placed.block.isUnset } else { false } }

    /// Things that ring or happen at one moment.
    struct Moment: Hashable, Sendable {
        let id: UUID
        let at: Int
    }
}

/// Everything that belongs in the day, in the order it happens.
struct DayLines: Sendable {
    var plan: DayPlanner.Plan
    var tasks: Set<UUID> = []
    /// Protocols under way. The wait in hand is always shown, for its timer.
    var underWay: Set<UUID> = []
    var meetings: [(id: String, range: Range<Int>)] = []
    /// Things for one moment are one line.
    var prep: [(at: Int, needs: [PrepPlanner.Need])] = []
    var thaws: [DayLine.Moment] = []
    var reminders: [DayLine.Moment] = []
    var timers: [DayLine.Moment] = []
    var leave: Int?
    /// Midnight. What comes later is another day's.
    var end = Int.max

    /// Shorter waits stay in the work around them. Nobody starts something else in one.
    static let shortest = 10 * 60

    var all: [DayLine] {
        var lines = Dictionary(grouping: plan.placed, by: \.job).flatMap { job, placed in
            tasks.contains(job) ? task(job, placed) : work(job, placed)
        }
        if let lunch = plan.lunch, !lunch.isEmpty {
            lines.append(DayLine(id: "lunch", kind: .lunch, start: lunch.lowerBound, end: lunch.upperBound))
        }
        lines += meetings.map { DayLine(id: "meeting \($0.id)", kind: .meeting($0.id), start: $0.range.lowerBound, end: $0.range.upperBound) }
        // Everything for one minute is one trip.
        lines += Dictionary(grouping: prep) { $0.at / 60 }.values.compactMap { same in
            let needs = same.sorted { $0.at < $1.at }.flatMap(\.needs)
            guard let first = needs.first, let at = same.map(\.at).min() else { return nil }
            return DayLine(id: "prep \(first.id)", kind: .prep(needs), start: at, end: at)
        }
        lines += thaws.map { DayLine(id: "thaw \($0.id)", kind: .thaw($0.id), start: $0.at, end: $0.at) }
        lines += reminders.map { DayLine(id: "reminder \($0.id) \($0.at)", kind: .reminder($0.id), start: $0.at, end: $0.at) }
        lines += timers.map { DayLine(id: "timer \($0.id)", kind: .timer($0.id), start: $0.at, end: $0.at) }
        if let leave { lines.append(DayLine(id: "leave", kind: .leave, start: leave, end: leave)) }
        lines = lines.filter { $0.start < end }
        let waits = lines.filter { if case .wait = $0.kind { !$0.isUnset } else { false } }
        for index in lines.indices { lines[index].during = wait(around: lines[index], in: waits) }
        return lines.sorted { ($0.start, rank($0), $0.id) < ($1.start, rank($1), $1.id) }
    }

    private func task(_ id: UUID, _ placed: [DayPlanner.Placed]) -> [DayLine] {
        placed.map { DayLine(id: "task \(id)", kind: .task(id), start: $0.start, end: $0.end, isAbout: $0.block.isAbout) }
    }

    private func work(_ job: UUID, _ placed: [DayPlanner.Placed]) -> [DayLine] {
        var lines: [DayLine] = []
        var group: [DayPlanner.Placed] = []
        var (isAbout, isOpen) = (false, false)
        func close() {
            guard let first = group.first, let last = group.last else { return }
            lines.append(DayLine(
                id: "work \(job) \(first.block.step)", kind: .work(job, group), start: first.start, end: last.end,
                isAbout: isAbout, isOpen: isOpen))
            group = []
        }
        for (index, item) in placed.enumerated() {
            // Hands were busy elsewhere, so there is a pause before this one.
            if let last = group.last, last.end != item.start { close() }
            let isInHand = index == 0 && underWay.contains(job)
            if item.block.isHandsOn || !isInHand && !item.block.isUnset && item.block.seconds < Self.shortest && !isShared(item) {
                isAbout = isAbout || item.block.isAbout
                group.append(item)
            } else {
                close()
                isAbout = isAbout || item.block.isAbout
                lines.append(DayLine(
                    id: "wait \(job) \(item.block.step)", kind: .wait(job, item), start: item.start, end: item.end,
                    isAbout: isAbout, isOpen: isOpen))
                isOpen = isOpen || item.block.isUnset
            }
        }
        close()
        return lines
    }

    /// Something else was put in this wait after all.
    private func isShared(_ wait: DayPlanner.Placed) -> Bool {
        plan.placed.contains {
            $0.job != wait.job && $0.block.isHandsOn && $0.block.seconds > 0 && $0.start >= wait.start && $0.start < wait.end
        }
    }

    private func wait(around line: DayLine, in waits: [DayLine]) -> UUID? {
        waits.first { wait in
            guard case .wait(let job, let placed) = wait.kind, wait.id != line.id, !isLong(line), wait.end > wait.start else { return false }
            let own: UUID? = if case .work(let id, _) = line.kind { id } else { nil }
            return own != job && line.start >= wait.start && line.start < wait.end && line.end <= wait.end && placed.job == job
        }.flatMap { if case .wait(_, let placed) = $0.kind { placed.block.step } else { nil } }
    }

    /// These stand on their own, whatever else runs.
    private func isLong(_ line: DayLine) -> Bool {
        switch line.kind {
        case .wait, .leave: true
        default: false
        }
    }

    /// For things that begin together: get ready, then do.
    private func rank(_ line: DayLine) -> Int {
        switch line.kind {
        case .thaw, .prep: 0
        case .reminder, .timer: 1
        case .meeting, .lunch: 2
        case .work: 3
        // One without a time takes up none, and what follows it comes after it.
        case .wait: line.isUnset ? 2 : 4
        case .task: 5
        case .leave: 6
        }
    }
}
