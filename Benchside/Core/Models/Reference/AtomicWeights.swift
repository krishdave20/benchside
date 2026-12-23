import Foundation

/// An element as IUPAC lists it. (`Element` is taken by the parser.)
struct ChemicalElement: Hashable, Sendable {
    let number: Int
    let symbol: String
    let name: String
    /// Other spellings, such as "aluminum". For finding it only.
    let spellings: [String]
    /// Nil for elements with no standard atomic weight.
    let weight: AtomicWeight?
}

/// Kept as decimals, exactly as printed, so adding them up has no rounding error.
struct AtomicWeight: Hashable, Sendable {
    /// As printed. "1.0080" keeps its last zero.
    let printed: String
    let value: Decimal
    let uncertainty: Decimal
    /// Set for the elements whose weight varies between normal materials. `value` is then the single
    /// value IUPAC gives for everyday use.
    let interval: ClosedRange<Decimal>?
}

struct AtomicWeightTable: Sendable {
    let source: ReferenceSource
    /// Where the intervals are printed.
    let intervalSource: ReferenceSource
    let elements: [ChemicalElement]
    let symbols: Set<String>
    private let bySymbol: [String: ChemicalElement]

    init(source: ReferenceSource, intervalSource: ReferenceSource, elements: [ChemicalElement]) throws {
        self.source = source
        self.intervalSource = intervalSource
        self.elements = elements
        symbols = Set(elements.map(\.symbol))
        guard symbols.count == elements.count else { throw ReferenceError.repeated("element symbol") }
        bySymbol = Dictionary(uniqueKeysWithValues: elements.map { ($0.symbol, $0) })
    }

    subscript(symbol: String) -> ChemicalElement? { bySymbol[symbol] }

    func formula(_ text: String) throws(ChemicalFormula.Problem) -> ChemicalFormula {
        try ChemicalFormula(text, symbols: symbols)
    }

    /// Adds up the atomic weights.
    func molarMass(of formula: ChemicalFormula) throws(ChemicalFormula.Problem) -> FormulaMass {
        var parts: [FormulaMass.Part] = []
        // In the order they were written, each element once.
        for case .symbol(let symbol) in formula.pieces where !parts.contains(where: { $0.element.symbol == symbol }) {
            guard let element = bySymbol[symbol], let count = formula.atoms[symbol] else { throw .unknownSymbol(symbol) }
            guard let weight = element.weight else { throw .noStandardWeight(element.name) }
            parts.append(FormulaMass.Part(element: element, weight: weight, count: count))
        }
        return FormulaMass(formula: formula, parts: parts)
    }
}

/// A molar mass that was added up, with its working.
struct FormulaMass: Hashable, Sendable {
    struct Part: Hashable, Sendable {
        let element: ChemicalElement
        let weight: AtomicWeight
        let count: Decimal
    }

    let formula: ChemicalFormula
    let parts: [Part]

    /// Every digit of the sum.
    var exact: Decimal { parts.reduce(0) { $0 + $1.weight.value * $1.count } }
    /// The most the published uncertainties can add up to.
    var uncertainty: Decimal { parts.reduce(0) { $0 + $1.weight.uncertainty * $1.count } }

    /// Two decimals, or one when the atomic weights do not support two.
    var decimals: Int { uncertainty > Decimal(sign: .plus, exponent: -2, significand: 5) ? 1 : 2 }

    /// Rounded for showing.
    var molarMass: MolarMass {
        var (sum, rounded) = (exact, Decimal())
        NSDecimalRound(&rounded, &sum, decimals, .plain)
        return MolarMass(NSDecimalNumber(decimal: rounded).doubleValue, .gramsPerMole)
    }

    /// Elements that vary in nature, for which IUPAC's single value was used.
    var varying: [ChemicalElement] { parts.filter { $0.weight.interval != nil }.map(\.element) }
}
