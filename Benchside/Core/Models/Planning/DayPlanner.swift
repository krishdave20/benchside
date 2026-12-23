import Foundation

/// Fits several protocols into one day.
///
/// A person can do one hands-on thing at a time, while any number of waits run side by side. A
/// protocol that has not begun is moved as a whole, so its waits never get longer than written.
/// One under way cannot be moved. If two of those need hands at once, the later one waits, and the
/// extra time is reported.
///
/// Times are whole seconds after `now`, so nothing drifts when they are added up.
enum DayPlanner {
    /// One step, or the rest of one.
    struct Block: Hashable, Sendable {
        let step: UUID
        let name: String
        let seconds: Int
        let isHandsOn: Bool
        /// The time is an estimate.
        var isAbout = false
        /// A wait nobody has given a time. It takes up none here, so what follows is the earliest it can be.
        var isUnset = false
    }

    struct Job: Identifiable, Hashable, Sendable {
        let id: UUID
        let blocks: [Block]
        /// The person moved it here. It begins at the first moment from then that fits.
        var earliest = 0
        var isUnderWay = false
        /// Waits until this one is over.
        var after: UUID?
    }

    /// The part of the day somebody is there for.
    struct Hours: Hashable, Sendable {
        /// Seconds after the start of the plan.
        var end: Int
        /// The next morning. What an overnight wait leads to is not part of this day.
        var dawn: Int
    }

    struct Placed: Hashable, Sendable {
        let job: UUID
        let block: Block
        let start: Int
        /// How long the wait before this ran over, because hands were busy.
        var overrun = 0
        var end: Int { start + block.seconds }
    }

    struct Plan: Hashable, Sendable {
        /// In the order they happen.
        fileprivate(set) var placed: [Placed] = []
        let lunch: Range<Int>?
        /// Jobs that would keep somebody past the end of the day. They are not in `placed`.
        fileprivate(set) var left: [UUID] = []
        var end: Int { placed.map(\.end).max() ?? 0 }

        func blocks(of job: UUID) -> [Placed] { placed.filter { $0.job == job } }
    }

    /// Jobs earlier in the list get their time first. One the person moved goes before the rest,
    /// so the others are planned around it. With `hours`, whatever cannot be over in time is left out,
    /// and smaller things after it can have its place.
    static func plan(_ jobs: [Job], lunch: Range<Int>?, meetings: Meetings = Meetings(), hours: Hours? = nil) -> Plan {
        let lunch = lunch.map { afterCurrentStep($0, jobs) }
        var plan = Plan(lunch: lunch)
        var busy = lunch.map { $0.isEmpty ? [] : [$0] } ?? []
        var waiting = jobs.filter(\.isUnderWay) + jobs.filter { !$0.isUnderWay && $0.earliest > 0 }
            + jobs.filter { !$0.isUnderWay && $0.earliest <= 0 }
        let known = Set(jobs.map(\.id))
        var ends: [UUID: Int] = [:]
        while !waiting.isEmpty {
            // Two that wait for each other would never begin, so the first then goes ahead.
            let next = waiting.firstIndex { job in
                guard let after = job.after, known.contains(after) else { return true }
                return ends[after] != nil || plan.left.contains(after)
            }
            var job = waiting.remove(at: next ?? 0)
            if let after = job.after, !job.isUnderWay {
                if plan.left.contains(after) { plan.left.append(job.id); continue }
                job.earliest = max(job.earliest, ends[after] ?? 0)
            }
            let placed = place(job, around: busy, meetings)
            if let hours, !job.isUnderWay, !fits(placed, in: hours) { plan.left.append(job.id); continue }
            ends[job.id] = placed.map(\.end).max() ?? 0
            plan.placed += placed
            busy += placed.filter { $0.block.isHandsOn && $0.block.seconds > 0 }.map { $0.start..<$0.end }
        }
        let rank = Dictionary(uniqueKeysWithValues: jobs.enumerated().map { ($1.id, $0) })
        // The offset keeps steps of no length in their own order.
        plan.placed = plan.placed.enumerated().sorted {
            ($0.element.start, rank[$0.element.job] ?? 0, $0.offset) < ($1.element.start, rank[$1.element.job] ?? 0, $1.offset)
        }.map(\.element)
        return plan
    }

    /// Nobody has to stay for a wait at the very end, or for one that lasts until the next morning.
    private static func fits(_ placed: [Placed], in hours: Hours) -> Bool {
        placed.allSatisfy { item in
            (item.block.isHandsOn ? item.end : item.start) <= hours.end || item.start >= hours.dawn
        }
    }

    /// Someone in the middle of a step finishes it first, so lunch moves and the step does not.
    private static func afterCurrentStep(_ lunch: Range<Int>, _ jobs: [Job]) -> Range<Int> {
        let current = jobs.filter(\.isUnderWay).compactMap(\.blocks.first).filter(\.isHandsOn).reduce(0) { $0 + $1.seconds }
        return lunch.lowerBound >= current ? lunch : current..<(current + lunch.count)
    }

    /// Moves the whole job later until none of its hands-on steps meets anything. Each move is the
    /// smallest that clears one overlap, so the first fit found is the earliest there is.
    static func slide(_ job: Job, around busy: [Range<Int>]) -> [Placed] {
        let offsets = offsets(job.blocks)
        let hands = zip(job.blocks, offsets).filter { $0.0.isHandsOn && $0.0.seconds > 0 }
        var start = max(0, job.earliest)
        var moved = true
        while moved {
            moved = false
            for (block, offset) in hands {
                let mine = (start + offset)..<(start + offset + block.seconds)
                if let hit = busy.first(where: { $0.overlaps(mine) }) {
                    start = hit.upperBound - offset
                    moved = true
                }
            }
        }
        return zip(job.blocks, offsets).map { Placed(job: job.id, block: $0, start: start + $1) }
    }

    /// Starts at once. A hands-on step waits for free hands, which makes the wait before it longer.
    static func stretch(_ job: Job, around busy: [Range<Int>]) -> [Placed] {
        var time = 0
        return job.blocks.map { block in
            let due = time
            if block.isHandsOn, block.seconds > 0 {
                while let hit = busy.first(where: { $0.overlaps(time..<(time + block.seconds)) }) { time = hit.upperBound }
            }
            defer { time += block.seconds }
            return Placed(job: job.id, block: block, start: time, overrun: time - due)
        }
    }

    private static func offsets(_ blocks: [Block]) -> [Int] {
        var time = 0
        return blocks.map { block in
            defer { time += block.seconds }
            return time
        }
    }
}
