import Foundation

extension DayPlan {
    /// Less than this is not worth a word.
    private static let mostSlack = 5 * 60

    /// Remembers when things were to begin. Until the day has begun, a later start is only a later
    /// start, so `hasBegun` is false and the times move along. A time the person set is kept either way.
    mutating func expect(_ starts: [UUID: Date], hasBegun: Bool) {
        var new = expected ?? [:]
        let fixed = Set((items.filter { $0.notBefore != nil }.map(\.id)) + (tasks ?? []).filter { $0.notBefore != nil }.map(\.id))
        for (id, start) in starts where new[id] == nil || !(hasBegun || fixed.contains(id)) { new[id] = start }
        expected = new.filter { starts[$0.key] != nil }
    }

    /// How many seconds behind the day is. Nil if it is on time, or nearly.
    func late(_ starts: [UUID: Date]) -> Int? {
        let most = starts.compactMap { id, start in expected?[id].map { Int(start.timeIntervalSince($0)) } }.max() ?? 0
        return most >= Self.mostSlack ? most : nil
    }
}
