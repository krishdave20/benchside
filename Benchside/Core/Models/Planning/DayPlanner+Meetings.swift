import Foundation

/// Plans around meetings, which cannot be moved.
///
/// A wait may run through a meeting. A hands-on step may not, and neither may a moment when
/// somebody has to be there: the start of a protocol, or the end of a wait that another step follows.
extension DayPlanner {
    struct Meetings: Sendable {
        /// In seconds after the start of the plan, like everything else in it.
        var times: [Range<Int>] = []
        /// The last moment a protocol may be pushed to, given when it would have begun without
        /// meetings. After that a clash is better than a protocol in the middle of the night.
        var latestStart: @Sendable (Int) -> Int = { _ in .max }
    }

    static func place(_ job: Job, around busy: [Range<Int>], _ meetings: Meetings) -> [Placed] {
        guard !meetings.times.isEmpty else { return job.isUnderWay ? stretch(job, around: busy) : slide(job, around: busy) }
        return job.isUnderWay ? stretch(job, around: busy, meetings.times) : slide(job, around: busy, meetings)
    }

    /// Later until it fits. If that takes too long, it goes where it would have been without
    /// meetings, and `Plan.clashes` says what is in the way.
    private static func slide(_ job: Job, around busy: [Range<Int>], _ meetings: Meetings) -> [Placed] {
        let plain = slide(job, around: busy)
        guard let first = plain.first else { return plain }
        let latest = meetings.latestStart(first.start)
        var job = job
        while true {
            let placed = slide(job, around: busy + meetings.times)
            guard let start = placed.first?.start, start <= latest else { return plain }
            // Somebody has to be there when a step begins, even one that is only a wait.
            let hit = placed.indices.lazy.filter { !followsHands($0, in: job.blocks) }.compactMap { index in
                let begins = placed[index].start
                return meetings.times.first { $0.contains(begins) }.map { $0.upperBound - begins }
            }.first
            guard let hit else { return placed }
            job.earliest = start + hit
        }
    }

    /// A wait begins as the hands-on step before it ends, so that step already keeps it out of a
    /// meeting. Setting something going and then leaving for one is fine.
    private static func followsHands(_ index: Int, in blocks: [Block]) -> Bool {
        index > 0 && !blocks[index].isHandsOn && blocks[index - 1].isHandsOn
    }

    /// One under way starts now, and whatever comes after a meeting waits for its end. The step in
    /// hand goes on, because nobody can plan it away.
    private static func stretch(_ job: Job, around busy: [Range<Int>], _ meetings: [Range<Int>]) -> [Placed] {
        var time = 0
        return job.blocks.enumerated().map { index, block in
            let due = time
            let hands = block.isHandsOn ? block.seconds : 0
            func isIn(_ range: Range<Int>) -> Bool {
                hands > 0 ? range.overlaps(time..<(time + hands)) : range.contains(time)
            }
            while true {
                if hands > 0, let hit = busy.first(where: isIn) { time = hit.upperBound; continue }
                if index == 0 && time == 0 || followsHands(index, in: job.blocks) { break }
                guard let hit = meetings.first(where: isIn) else { break }
                time = hit.upperBound
            }
            defer { time += block.seconds }
            return Placed(job: job.id, block: block, start: time, overrun: time - due)
        }
    }

    // MARK: What could not be avoided

    struct Clash: Hashable, Sendable {
        enum Kind: Hashable, Sendable {
            /// The step needs hands during the meeting.
            case handsOn
            /// The wait ends during the meeting, and something comes after it.
            case waitEnds
            /// A wait has to be started during the meeting.
            case begins
        }
        let job: UUID
        let step: String
        let kind: Kind
    }
}

extension DayPlanner.Plan {
    /// Whatever needs somebody during this meeting, in the order it happens. A protocol under way
    /// has begun already, so its first step cannot begin in one.
    func clashes(with meeting: Range<Int>, underWay: Set<UUID> = []) -> [DayPlanner.Clash] {
        placed.enumerated().compactMap { index, item in
            let next = placed[(index + 1)...].first { $0.job == item.job }
            let kind: DayPlanner.Clash.Kind?
            if item.block.isHandsOn {
                kind = needsHands(item, during: meeting) ? .handsOn : nil
            } else if let next, meeting.contains(item.end) {
                // The next step says it better if it falls in the meeting too.
                kind = next.block.isHandsOn && needsHands(next, during: meeting) ? nil : .waitEnds
            } else {
                let isFirst = !placed[..<index].contains { $0.job == item.job }
                kind = isFirst && !underWay.contains(item.job) && meeting.contains(item.start) ? .begins : nil
            }
            return kind.map { .init(job: item.job, step: item.block.name, kind: $0) }
        }
    }

    private func needsHands(_ item: DayPlanner.Placed, during meeting: Range<Int>) -> Bool {
        item.block.seconds > 0 ? meeting.overlaps(item.start..<item.end) : meeting.contains(item.start)
    }
}
