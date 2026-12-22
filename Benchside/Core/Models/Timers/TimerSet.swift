import Foundation

/// All the timers someone has going, in the order they were started.
struct TimerSet: Hashable, Sendable {
    enum Match: Hashable, Sendable {
        case none
        case one(TimerRun.ID)
        /// The app has to ask which.
        case several([TimerRun.ID])
    }

    struct Clash: Hashable, Sendable {
        let first: TimerRun.ID
        let second: TimerRun.ID
    }

    private(set) var runs: [TimerRun] = []

    init(runs: [TimerRun] = []) { self.runs = runs }

    subscript(id: TimerRun.ID) -> TimerRun? { runs.first { $0.id == id } }

    mutating func add(_ run: TimerRun) { runs.append(run) }

    mutating func remove(_ id: TimerRun.ID) { runs.removeAll { $0.id == id } }

    /// Returns what `change` returns, or false if there is no such timer.
    mutating func change(_ id: TimerRun.ID, _ change: (inout TimerRun) -> Bool) -> Bool {
        guard let index = runs.firstIndex(where: { $0.id == id }) else { return false }
        return change(&runs[index])
    }

    /// Soonest to end first, then those waiting for someone, then paused ones.
    func inOrder(at date: Date) -> [TimerRun] {
        func rank(_ run: TimerRun) -> (Int, Date) {
            if run.phase(at: date) == .paused { return (2, .distantFuture) }
            guard let finish = run.estimatedFinish(at: date) else { return (1, .distantFuture) }
            return (0, finish)
        }
        return runs.map { (run: $0, rank: rank($0)) }.sorted { $0.rank < $1.rank }.map(\.run)
    }

    /// Finds a timer by what someone called it. The full name wins over part of one, and only
    /// whole words count. No name means the only timer still going.
    func find(_ name: String?, at date: Date) -> Match {
        guard let name else { return match(runs.filter { $0.phase(at: date) != .finished }) }
        let wanted = Self.words(name)
        guard !wanted.isEmpty else { return .none }
        let named = runs.map { (run: $0, words: Self.words($0.name ?? "")) }
        let exact = named.filter { $0.words == wanted }
        let found = exact.isEmpty ? named.filter { Set(wanted).isSubset(of: $0.words) } : exact
        return match(found.map(\.run))
    }

    /// Neighbors in time that end within a minute of each other, so one person cannot do both.
    func clashes(at date: Date) -> [Clash] {
        let ends = runs.filter { $0.phase(at: date) == .running }
            .compactMap { run in run.estimatedFinish(at: date).map { (id: run.id, date: $0) } }
            .sorted { $0.date < $1.date }
        return zip(ends, ends.dropFirst())
            .filter { $1.date.timeIntervalSince($0.date) <= 60.001 }
            .map { Clash(first: $0.id, second: $1.id) }
    }

    private func match(_ found: [TimerRun]) -> Match {
        guard let first = found.first else { return .none }
        return found.count == 1 ? .one(first.id) : .several(found.map(\.id))
    }

    private static func words(_ text: String) -> [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
}
