import Foundation

/// The game: a rotor with a few tubes in it, and a few more to put in so that it balances. All tubes
/// weigh the same here. It is a puzzle, and not advice for a real rotor.
struct RotorPuzzle: Equatable, Sendable {
    static let holes = 12
    static let rounds = 5

    /// These were in the rotor at the start and stay put.
    let fixed: Set<Int>
    let toPlace: Int
    private(set) var placed: Set<Int> = []

    init(fixed: Set<Int>, toPlace: Int) {
        self.fixed = fixed
        self.toPlace = toPlace
    }

    /// Starts from a balanced rotor and takes some tubes out, so there is always an answer. Rounds
    /// count from 0 and get harder.
    init(round: Int, using random: inout some RandomNumberGenerator) {
        let taken = round < 2 ? 1 : round < 4 ? 2 : 3
        while true {
            var full: Set<Int> = []
            // Two across from each other, or three spread evenly. Both balance by themselves.
            for _ in 0..<(round < 2 ? 2 : 3) {
                let start = Int.random(in: 0..<Self.holes, using: &random)
                let step = Bool.random(using: &random) ? 6 : 4
                let group = Set(stride(from: 0, to: Self.holes, by: step).map { (start + $0) % Self.holes })
                if full.isDisjoint(with: group) { full.formUnion(group) }
            }
            let fixed = full.subtracting(full.sorted().shuffled(using: &random).prefix(taken))
            guard fixed.count >= 2, !Self.isBalanced(fixed) else { continue }
            self.init(fixed: fixed, toPlace: taken)
            return
        }
    }

    var left: Int { toPlace - placed.count }
    var isSolved: Bool { left == 0 && Self.isBalanced(fixed.union(placed)) }

    /// Puts a tube in an empty hole, or takes one of the person's own out again.
    mutating func tap(_ hole: Int) {
        guard (0..<Self.holes).contains(hole), !fixed.contains(hole), !isSolved else { return }
        if placed.remove(hole) == nil, left > 0 { placed.insert(hole) }
    }

    /// The pulls of all the tubes cancel out.
    static func isBalanced(_ tubes: Set<Int>) -> Bool {
        let angles = tubes.map { Double($0) / Double(holes) * 2 * .pi }
        let (x, y) = (angles.map { cos($0) }.reduce(0, +), angles.map { sin($0) }.reduce(0, +))
        // Rounding leaves a little over. The smallest real pull with twelve holes is far bigger.
        return hypot(x, y) < 1e-6
    }
}
