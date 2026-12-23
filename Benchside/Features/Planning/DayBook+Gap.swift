import Foundation

extension DayBook {
    struct GapLook: Hashable {
        let gap: GapFinder.Gap
        let filling: GapFinder.Filling
    }

    /// The next wait in the day, and what fits in it. Nil if nothing would be said about it.
    func gapLook(_ day: Day) -> GapLook? {
        var waits = day.plan.placed
        var busy = [day.plan.lunch].compactMap(\.self)
            + day.meetings.filter { !$0.isLeftOut }.map { $0.range(from: day.start) }
        for row in day.rows {
            guard case .underWay = row.state else { continue }
            busy += row.placed.filter { $0.block.isHandsOn && $0.block.seconds > 0 }.map { $0.start..<$0.end }
        }
        // A wait nothing is timing has no known end.
        let loose = Set(day.rows.filter { if case .underWay = $0.state { $0.timer == nil } else { false } }.map(\.id))
        waits.removeAll { loose.contains($0.job) }
        guard let gap = GapFinder.next(waits, around: busy) else { return nil }
        let candidates = day.rows.compactMap { row -> GapFinder.Candidate? in
            // One that begins before the gap is not waiting to be fitted in, and one that somebody moved
            // to later was moved on purpose.
            guard row.state == .waiting, row.id != gap.job, (row.placed.first?.start ?? .max) >= gap.start,
                row.notBefore.map({ $0 <= day.date(gap.start) }) ?? true
            else { return nil }
            return .init(id: row.id, steps: row.steps.map {
                let timing = plan.timing($0)
                return .init(name: $0.name, seconds: timing.seconds, isHandsOn: timing.isHandsOn)
            })
        }
        let filling = GapFinder.fill(gap, with: candidates)
        return filling == .init() ? nil : GapLook(gap: gap, filling: filling)
    }

    /// What the protocols still to do have in common.
    func sharedWork(_ day: Day) -> [SharedWork] {
        SharedWork.find(in: day.rows.filter { $0.state != .done }.map {
            .init(id: $0.id, materials: $0.materials, steps: $0.steps.map(\.name))
        })
    }
}
