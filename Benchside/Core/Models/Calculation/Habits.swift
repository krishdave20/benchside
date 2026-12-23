import Foundation

/// The values somebody puts in a calculator, counted, so the usual one can be suggested. It is plain
/// counting on the phone. Only the last few of each are kept, so a new habit soon beats an old one.
struct Habits: Codable, Equatable, Sendable {
    /// A number as it was typed, with the unit that was next to it. Counts and ratios have none.
    struct Value: Codable, Hashable, Sendable {
        var number: Double
        var unit: String?
    }

    struct Suggestion: Equatable, Sendable {
        var value: Value
        /// How many of the last few times.
        var times: Int
    }

    /// Both are this app's own choice.
    static let kept = 12
    static let fewest = 3

    /// The last few values for each place, oldest first.
    private(set) var values: [String: [Value]] = [:]

    var isEmpty: Bool { values.isEmpty }

    mutating func add(_ value: Value, for place: String) {
        // One that is not a number could not be saved, and would take the rest down with it.
        guard value.number.isFinite else { return }
        values[place] = Array(((values[place] ?? []) + [value]).suffix(Self.kept))
    }

    /// The one used most, if that was at least three times and at least half of them. Of two that are
    /// even, the one used last.
    func suggestion(for place: String) -> Suggestion? {
        let recent = values[place] ?? []
        let counts = Dictionary(recent.map { ($0, 1) }, uniquingKeysWith: +)
        guard let most = counts.values.max(), most >= Self.fewest, most * 2 >= recent.count,
            let value = recent.last(where: { counts[$0] == most }) else { return nil }
        return Suggestion(value: value, times: most)
    }

    // MARK: Saving

    static let key = "habits"
    static let offKey = "habitsOff"

    static func read(_ data: Data?) -> Habits { data.flatMap { try? JSONDecoder().decode(Habits.self, from: $0) } ?? Habits() }

    static func saved(in defaults: UserDefaults = .standard) -> Habits { read(defaults.data(forKey: key)) }

    func save(to defaults: UserDefaults = .standard) { defaults.set(try? JSONEncoder().encode(self), forKey: Self.key) }

    static func forget(in defaults: UserDefaults = .standard) { defaults.removeObject(forKey: key) }
}
