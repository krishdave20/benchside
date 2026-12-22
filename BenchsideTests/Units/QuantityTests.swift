import Foundation
import Lexicon
import Testing

@testable import Benchside

@Suite struct QuantityTests {
    @Test func convertsWithinADimension() {
        #expect(close(Volume(1, .liters).value(in: .microliters), 1e6))
        #expect(close(Volume(250, .nanoliters).value(in: .microliters), 0.25))
        #expect(close(Mass(2.5, .milligrams).value(in: .micrograms), 2500))
        #expect(close(Mass(100, .picograms).value(in: .micrograms), 1e-4))
        #expect(close(MolarConcentration(0.5, .millimolar).value(in: .micromolar), 500))
        #expect(close(Amount(25, .nanomoles).value(in: .picomoles), 25_000))
        #expect(close(TimeSpan(1.5, .hours).value(in: .minutes), 90))
        #expect(close(Length(8.4, .centimeters).value(in: .millimeters), 84))
    }

    @Test func massConcentrationNamesForTheSameThingAgree() {
        // 1 g/L = 1 mg/mL = 1 ug/uL = 1000 ug/mL = 1000 ng/uL
        let one = MassConcentration(1, .gramsPerLiter)
        #expect(close(one, MassConcentration(1, .milligramsPerMilliliter)))
        #expect(close(one, MassConcentration(1, .microgramsPerMicroliter)))
        #expect(close(one, MassConcentration(1000, .microgramsPerMilliliter)))
        #expect(close(one, MassConcentration(1000, .nanogramsPerMicroliter)))
    }

    @Test func arithmeticAndOrder() {
        let sum = Volume(1, .milliliters) + Volume(500, .microliters)
        #expect(close(sum, Volume(1.5, .milliliters)))
        #expect(close(sum - Volume(1, .milliliters), Volume(500, .microliters)))
        #expect(close(Volume(2, .milliliters) / Volume(500, .microliters), 4))
        #expect(Volume(999, .microliters) < Volume(1, .milliliters))
    }

    @Test func everyUnitRoundTrips() {
        func check<Q: Quantity>(_: Q.Type) {
            for unit in Q.Unit.allCases {
                #expect(close(Q(3.7, unit).value(in: unit), 3.7), "\(unit.rawValue)")
            }
        }
        check(Volume.self); check(Mass.self); check(MassConcentration.self)
        check(MolarConcentration.self); check(Amount.self); check(TimeSpan.self)
        check(RotationalSpeed.self); check(CentrifugalForce.self); check(Length.self)
        check(Area.self); check(CellDensity.self); check(SurfaceDensity.self)
        check(FoldConcentration.self); check(DilutionFactor.self); check(SequenceLength.self)
        check(ActivityConcentration.self); check(ColonyDensity.self); check(GrowthRate.self)
    }

    /// The parser will turn lexicon symbols into units, so the spelling has to match exactly,
    /// including which of the two Unicode micro signs is used.
    @Test func lexiconSymbolsMatchUnits() throws {
        let symbols = Set(try LabLexicon.bundled().terms.filter { $0.category == .unit }.map(\.canonical))
        let expected =
            Volume.Unit.allCases.filter { $0 != .nanoliters }.map(\.rawValue)
            + [Mass.Unit.grams, .milligrams, .micrograms, .nanograms].map(\.rawValue)
            + [MolarConcentration.Unit.molar, .millimolar, .micromolar, .nanomolar].map(\.rawValue)
            + [Amount.Unit.moles, .millimoles, .micromoles, .nanomoles, .picomoles].map(\.rawValue)
        for symbol in expected {
            #expect(symbols.contains(symbol), "\(symbol)")
        }
    }

    @Test func recordsSurviveSaving() throws {
        let record = try Dilution.stockVolume(
            stock: MassConcentration(100, .milligramsPerMilliliter),
            target: MassConcentration(100, .microgramsPerMilliliter),
            finalVolume: Volume(100, .microliters)
        ).record
        let data = try JSONEncoder().encode(record)
        #expect(try JSONDecoder().decode(CalculationRecord.self, from: data) == record)
        #expect(!record.warnings.isEmpty)
    }
}
