/// Tells whether tubes of equal mass around a circle pull equally in every direction.
///
/// Each place is an arrow from the center, one of the n-th roots of unity, and the rotor is balanced
/// when the arrows add up to nothing. With decimals a sum is only ever close to zero, so this works
/// in whole numbers: arrows cancel exactly when the polynomial with a term x^i for each place i is a
/// multiple of the n-th cyclotomic polynomial, the smallest one that has those arrows as its roots.
struct RootSum: Sendable {
    let places: Int
    private let cyclotomic: [Int]

    init(places: Int) {
        self.places = places
        cyclotomic = Self.cyclotomic(places)
    }

    func isZero(_ filled: some Sequence<Int>) -> Bool {
        var terms = Array(repeating: 0, count: places)
        for place in filled {
            guard terms.indices.contains(place) else { return false }
            terms[place] += 1
        }
        return Self.divide(terms, by: cyclotomic).remainder.allSatisfy { $0 == 0 }
    }

    /// Lowest power first. x^n − 1 is the product of these over all divisors of n, so dividing out the
    /// smaller ones leaves the last.
    static func cyclotomic(_ n: Int) -> [Int] {
        var left = [-1] + Array(repeating: 0, count: n - 1) + [1]
        for divisor in 1..<n where n % divisor == 0 { left = divide(left, by: cyclotomic(divisor)).quotient }
        return left
    }

    /// Long division by a polynomial that starts with 1, so everything stays a whole number.
    private static func divide(_ top: [Int], by bottom: [Int]) -> (quotient: [Int], remainder: [Int]) {
        guard top.count >= bottom.count else { return ([], top) }
        var rest = top
        var quotient = Array(repeating: 0, count: top.count - bottom.count + 1)
        for shift in quotient.indices.reversed() {
            let factor = rest[shift + bottom.count - 1]
            quotient[shift] = factor
            guard factor != 0 else { continue }
            for index in bottom.indices { rest[shift + index] -= factor * bottom[index] }
        }
        return (quotient, rest)
    }
}
