/// Nine squares of things that happen in every lab. A card lasts until the person wants a new one.
struct BingoCard: Codable, Equatable, Sendable {
    /// How many different squares there are. The words are `fun.bingo.1` and up.
    static let squareCount = 18
    static let side = 3

    /// The number of the words in each place, left to right and down.
    let squares: [Int]
    private(set) var marked: Set<Int> = []

    init(using random: inout some RandomNumberGenerator) {
        squares = Array((1...Self.squareCount).shuffled(using: &random).prefix(Self.side * Self.side))
    }

    /// False for a card that was damaged or comes from a version with other squares.
    var isUsable: Bool {
        squares.count == Self.side * Self.side && Set(squares).count == squares.count
            && squares.allSatisfy { (1...Self.squareCount).contains($0) }
    }

    /// A second tap takes the mark off.
    mutating func tap(_ place: Int) {
        guard squares.indices.contains(place) else { return }
        if marked.remove(place) == nil { marked.insert(place) }
    }

    private static let lines: [Set<Int>] = {
        let range = 0..<side
        let rows = range.map { row in Set(range.map { row * side + $0 }) }
        let columns = range.map { column in Set(range.map { $0 * side + column }) }
        return rows + columns + [Set(range.map { $0 * (side + 1) }), Set(range.map { ($0 + 1) * (side - 1) })]
    }()

    /// Every place that is part of a full line.
    var winning: Set<Int> { Self.lines.filter { $0.isSubset(of: marked) }.reduce(into: []) { $0.formUnion($1) } }
    var hasBingo: Bool { !winning.isEmpty }
}
