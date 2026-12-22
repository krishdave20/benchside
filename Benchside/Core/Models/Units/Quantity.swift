/// A unit of measurement. The raw value is the symbol shown on screen.
protocol QuantityUnit: RawRepresentable, CaseIterable, Sendable where RawValue == String {
    /// How many base units one of these is worth.
    var scale: Double { get }
}

/// A number that knows what it measures.
///
/// Each kind of measurement is its own type, so adding a mass to a volume does not compile.
/// The number is stored in one base unit per type. Reading it always names a unit:
/// `volume.value(in: .microliters)`.
protocol Quantity: Hashable, Comparable, Codable, Sendable {
    associatedtype Unit: QuantityUnit
    var baseValue: Double { get }
    init(baseValue: Double)
    /// The same quantity as a case of `RecordedValue`, for the session log.
    var recorded: RecordedValue { get }
}

extension Quantity {
    init(_ value: Double, _ unit: Unit) {
        self.init(baseValue: value * unit.scale)
    }

    func value(in unit: Unit) -> Double {
        baseValue / unit.scale
    }

    static func < (a: Self, b: Self) -> Bool { a.baseValue < b.baseValue }
    static func + (a: Self, b: Self) -> Self { Self(baseValue: a.baseValue + b.baseValue) }
    static func - (a: Self, b: Self) -> Self { Self(baseValue: a.baseValue - b.baseValue) }
    static func * (a: Self, factor: Double) -> Self { Self(baseValue: a.baseValue * factor) }
    static func / (a: Self, divisor: Double) -> Self { Self(baseValue: a.baseValue / divisor) }
    /// Dividing two of the same kind leaves a plain ratio.
    static func / (a: Self, b: Self) -> Double { a.baseValue / b.baseValue }
}

/// Quantities that C1V1 applies to. The generic dilution code needs both concentrations to
/// be the same type, so mg/mL can never be diluted to mM by mistake.
protocol Concentration: Quantity {}
