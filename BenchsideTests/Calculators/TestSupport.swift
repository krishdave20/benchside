import Testing

@testable import Benchside

/// True when two numbers agree to about seven significant figures.
func close(_ a: Double, _ b: Double, relative: Double = 1e-7) -> Bool {
    abs(a - b) <= relative * max(abs(a), abs(b))
}

func close<Q: Quantity>(_ a: Q, _ b: Q, relative: Double = 1e-7) -> Bool {
    close(a.baseValue, b.baseValue, relative: relative)
}

/// Inputs that every calculator must refuse.
let badNumbers: [Double] = [0, -1, .nan, .infinity, -.infinity]

/// Expects `body` to refuse `value` and to name the field that was wrong.
func expectRejected(
    _ value: Double, _ field: Field, sourceLocation: SourceLocation = #_sourceLocation,
    _ body: () throws -> Void
) {
    let expected: CalculationError = value.isFinite ? .notPositive(field) : .notFinite(field)
    #expect(throws: expected, sourceLocation: sourceLocation) { try body() }
}
