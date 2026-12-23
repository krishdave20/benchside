/// Where tubes of equal mass go in a rotor with one ring of evenly spaced places.
struct RotorPlan: Hashable, Sendable {
    enum Problem: Error, Hashable {
        case places(ClosedRange<Int>)
        case noTubes
        case tooMany(places: Int)
        /// No layout was found that passes the check. It never happens for a size in `sizes`, which is
        /// tested, but a wrong layout must not get out if that ever changes.
        case noLayout
    }

    /// The sizes every layout has been tested for. This app's own limit.
    static let sizes = 2...48

    let places: Int
    let tubes: Int
    /// Counted from 1, clockwise.
    let tubePlaces: [Int]
    /// Where tubes of the same mass have to be added. Empty if the tubes balance by themselves.
    let balancePlaces: [Int]

    init(places: Int, tubes: Int) throws {
        guard Self.sizes.contains(places) else { throw Problem.places(Self.sizes) }
        guard tubes > 0 else { throw Problem.noTubes }
        guard tubes <= places else { throw Problem.tooMany(places: places) }
        self.places = places
        self.tubes = tubes
        let check = RootSum(places: places)
        // A full rotor always balances, so this ends there at the latest.
        for total in tubes...places {
            guard let layout = Self.layout(places: places, tubes: total) else { continue }
            guard Set(layout).count == total, check.isZero(layout) else { throw Problem.noLayout }
            let numbers = layout.sorted().map { $0 + 1 }
            tubePlaces = Array(numbers.prefix(tubes))
            balancePlaces = Array(numbers.dropFirst(tubes))
            return
        }
        throw Problem.noLayout
    }

    var isBalancedAlone: Bool { balancePlaces.isEmpty }

    // MARK: Finding a layout

    /// Places counted from 0, or nil if this many tubes cannot balance.
    static func layout(places n: Int, tubes k: Int) -> [Int]? {
        if k == n { return Array(0..<n) }
        // As even as it goes. If the two numbers share a divisor, the pattern repeats that many times
        // around the circle, so it balances.
        if commonDivisor(n, k) > 1 { return (0..<k).map { $0 * n / k } }
        // The empty places balance whenever the tubes do, because a full rotor does.
        if k * 2 > n {
            guard let empty = layout(places: n, tubes: n - k) else { return nil }
            return (0..<n).filter { !empty.contains($0) }
        }
        let primes = primeDivisors(n)
        // Both the tubes and the empty places have to be made up of pairs, triangles and so on.
        guard isSum(k, of: primes), isSum(n - k, of: primes) else { return nil }
        return polygons(places: n, tubes: k, primes: primes)
    }

    /// Fills the rotor with regular shapes that don't overlap: opposite pairs, triangles, pentagons.
    private static func polygons(places n: Int, tubes: Int, primes: [Int]) -> [Int]? {
        let shapes = primes.reversed().flatMap { sides in
            (0..<n / sides).map { start in (0..<sides).map { start + $0 * n / sides } }
        }
        func place(_ left: Int, from first: Int, _ taken: Set<Int>) -> Set<Int>? {
            if left == 0 { return taken }
            for index in shapes.indices.dropFirst(first) where shapes[index].count <= left {
                guard taken.isDisjoint(with: shapes[index]) else { continue }
                if let done = place(left - shapes[index].count, from: index + 1, taken.union(shapes[index])) { return done }
            }
            return nil
        }
        return place(tubes, from: 0, []).map { $0.sorted() }
    }

    private static func commonDivisor(_ a: Int, _ b: Int) -> Int { b == 0 ? a : commonDivisor(b, a % b) }

    private static func isPrime(_ n: Int) -> Bool { !(2..<n).contains { n % $0 == 0 } }

    static func primeDivisors(_ n: Int) -> [Int] {
        (2...n).filter { n % $0 == 0 && isPrime($0) }
    }

    static func isSum(_ total: Int, of parts: [Int]) -> Bool {
        var reached = Set([0])
        for sum in 1...max(total, 1) where parts.contains(where: { reached.contains(sum - $0) }) { reached.insert(sum) }
        return reached.contains(total)
    }

    // MARK: The record

    var record: CalculationRecord {
        func list(_ numbers: [Int]) -> RecordedValue { .text(numbers.map(String.init).joined(separator: ", ")) }
        let balance = balancePlaces.isEmpty ? [] : [
            RecordedItem(.balanceTubes, .count(balancePlaces.count)), RecordedItem(.balancePlaces, list(balancePlaces)),
        ]
        return CalculationRecord(
            kind: .rotorBalance,
            inputs: [RecordedItem(.rotorPlaces, .count(places)), RecordedItem(.tubes, .count(tubes))],
            formula: Formula.rotorBalance, results: [RecordedItem(.tubePlaces, list(tubePlaces))] + balance, warnings: [])
    }
}
