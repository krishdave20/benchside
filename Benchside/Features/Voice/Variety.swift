/// Picks a way to say something, and never the same one twice in a row.
@MainActor final class Variety {
    /// The number of the way that was picked last, whatever it was about.
    private var last: Int?
    private let random: (Int) -> Int

    init(random: @escaping (Int) -> Int = { .random(in: 0..<$0) }) { self.random = random }

    func pick(_ ways: [String]) -> String? {
        guard ways.count > 1 else { return ways.first }
        var index = random(ways.count)
        if index == last { index = (index + 1) % ways.count }
        last = index
        return ways[index]
    }
}
