import Foundation
import Testing

@testable import Benchside

/// Only the math, so these run without the app.
@Suite struct BenchMathTests {
    private let us = Locale(identifier: "en_US")

    struct Line: Sendable {
        let typed: String
        let value: RecordedValue
        let reading: String
    }

    /// Worked by hand.
    static let lines: [Line] = [
        // 4.5 mL and a tenth of it
        Line(typed: "3 x 1.5 mL + 10%", value: .volume(Volume(4.95, .milliliters)), reading: "(3 × 1.5 mL) × (1 + 10%)"),
        Line(typed: "3x1.5mL+10%", value: .volume(Volume(4.95, .milliliters)), reading: "(3 × 1.5 mL) × (1 + 10%)"),
        Line(typed: "1 mL + 500 uL", value: .volume(Volume(1.5, .milliliters)), reading: "1 mL + 500 µL"),
        Line(typed: "1 mL + 2 mL * 3", value: .volume(Volume(7, .milliliters)), reading: "1 mL + (2 mL × 3)"),
        Line(typed: "(1 mL + 2 mL) x 3", value: .volume(Volume(9, .milliliters)), reading: "(1 mL + 2 mL) × 3"),
        // From left to right: 6 ÷ 2 is 3, and three times that is 9.
        Line(typed: "6/2x3", value: .ratio(9), reading: "(6 ÷ 2) × 3"),
        Line(typed: "50 mL − 20%", value: .volume(Volume(40, .milliliters)), reading: "50 mL × (1 − 20%)"),
        // The percent is of both, 3 mL.
        Line(typed: "1 mL + 2 mL + 10%", value: .volume(Volume(3.3, .milliliters)), reading: "(1 mL + 2 mL) × (1 + 10%)"),
        // Here it is only of the 2 mL.
        Line(typed: "1 mL + 10% of 2 mL", value: .volume(Volume(1.2, .milliliters)), reading: "1 mL + (10% × 2 mL)"),
        Line(typed: "10 mL / 250 µL", value: .ratio(40), reading: "10 mL ÷ 250 µL"),
        // 6 mg, in 3 mL
        Line(typed: "2 mg/mL x 3 mL", value: .mass(Mass(6, .milligrams)), reading: "2 mg/mL × 3 mL"),
        Line(typed: "5 mg/10 mL", value: .massConcentration(MassConcentration(0.5, .milligramsPerMilliliter)), reading: "5 mg ÷ 10 mL"),
        // 1 µg at 250 ng/µL
        Line(typed: "1 µg / 250 ng/ul", value: .volume(Volume(4, .microliters)), reading: "1 µg ÷ 250 ng/µL"),
        Line(typed: "5.844 g / 58.44 g/mol", value: .amount(Amount(0.1, .moles)), reading: "5.844 g ÷ 58.44 g/mol"),
        Line(typed: "10 mM × 50 mL", value: .amount(Amount(0.5, .millimoles)), reading: "10 mM × 50 mL"),
        Line(typed: "3 x 45 s + 10 min", value: .time(TimeSpan(735, .seconds)), reading: "(3 × 45 s) + 10 min"),
        Line(typed: "2e-3 L", value: .volume(Volume(2, .milliliters)), reading: "2e-3 L"),
        Line(typed: "1,000 µL", value: .volume(Volume(1, .milliliters)), reading: "1,000 µL"),
        // Left over from rounding, so nothing.
        Line(typed: "0.3 mL - 0.1 mL - 0.2 mL", value: .volume(Volume(0, .milliliters)), reading: "(0.3 mL − 0.1 mL) − 0.2 mL"),
        Line(typed: "2 - 5", value: .ratio(-3), reading: "2 − 5"),
    ]

    @Test(arguments: lines) func answersMatchTheHandWorkedOnes(line: Line) throws {
        let answer = try BenchMath.solve(line.typed, locale: us)
        #expect(answer.reading == line.reading)
        guard let value = answer.value.quantity, let expected = line.value.quantity else {
            guard case (.ratio(let a), .ratio(let b)) = (answer.value, line.value) else {
                Issue.record("\(line.typed): \(answer.value)")
                return
            }
            #expect(close(a, b))
            return
        }
        #expect(type(of: value) == type(of: expected) && close(value.baseValue, expected.baseValue), "\(line.typed): \(value)")
    }

    static let refused: [(String, BenchMath.Problem)] = [
        ("", .incomplete), ("3 x", .incomplete), ("(1 mL + 2 mL", .incomplete),
        ("1.5 mL + 10 mg", .differentKinds("1.5 mL", "10 mg")),
        ("3 + 1 mL", .differentKinds("3", "1 mL")),
        // Molar and mass per volume are never the same without a molar mass.
        ("1 mM + 1 mg/mL", .differentKinds("1 mM", "1 mg/mL")),
        ("2 mL x 3 mL", .noSuchUnit), ("1 / 2 min", .noSuchUnit),
        ("10%", .percentOfNothing), ("10% + 1 mL", .percentOfNothing),
        ("1,5 mL", .badNumber("1,5")), ("1.5.2 mL", .badNumber("1.5.2")),
        ("5 m", .unknownUnit("m")), ("5 ML", .unknownUnit("ML")), ("5 MM", .unknownUnit("MM")), ("5 mg/kg", .unknownUnit("mg/kg")),
        ("3 1.5 mL", .unexpected("1.5 mL")), ("x 3", .unexpected("×")), ("3 mL)", .unexpected(")")), ("hello", .unexpected("hello")),
        ("-3 mL", .unexpected("−")), ("5²", .unexpected("²")),
        ("1 mL / 0", .dividedByZero), ("1 mL - 2 mL", .belowZero), ("9e30 x 9e30 x 9e30 x 9e30 x 9e30 x 9e30 x 9e30 x 9e30 x 9e30 x 9e30 x 9e30", .tooLarge),
    ]

    @Test(arguments: refused) func doubtfulLinesAreRefused(line: String, problem: BenchMath.Problem) {
        #expect(throws: problem, "\(line)") { try BenchMath.solve(line, locale: us) }
    }

    @Test func aCommaIsADecimalWhereItIsOne() throws {
        let german = Locale(identifier: "de_DE")
        #expect(try BenchMath.solve("1,5 mL x 2", locale: german).value == .volume(Volume(3, .milliliters)))
        #expect(throws: BenchMath.Problem.badNumber("1.5")) { try BenchMath.solve("1.5 mL", locale: german) }
    }

    /// Each unit the app can write can be typed, except the one that means three things.
    @Test func everyUnitIsKnown() {
        func check<Q: Quantity>(_: Q.Type) {
            for unit in Q.Unit.allCases where unit.rawValue != "m" { #expect(MathUnit.named(unit.rawValue)?.scale == unit.scale) }
        }
        check(Volume.self); check(Mass.self); check(Amount.self); check(TimeSpan.self); check(Length.self)
        check(MassConcentration.self); check(MolarConcentration.self); check(MolarMass.self)
        #expect(MathUnit.named("ug/ml")?.symbol == "µg/mL")
        #expect(MathUnit.named("\u{03BC}l")?.symbol == "µL")
        #expect(MathUnit.named("m") == nil)
    }

    @Test func aThousandParenthesesDoNotCrash() {
        #expect(throws: BenchMath.Problem.self) { try BenchMath.solve(String(repeating: "(", count: 100_000), locale: us) }
    }

    @Test func theRecordKeepsTheLineAsTyped() throws {
        let answer = try BenchMath.solve(" 3 x 1.5 mL + 10% ", locale: us)
        #expect(answer.hasShare)
        let record = BenchMath.record(" 3 x 1.5 mL + 10% ", answer)
        #expect(record.inputs.first?.value == .text("3 x 1.5 mL + 10%"))
        #expect(record.formula == "(3 × 1.5 mL) × (1 + 10%)")
    }
}
