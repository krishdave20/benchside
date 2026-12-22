import Lexicon
import Testing

@testable import Benchside

@Suite struct DilutionTests {
    let stock = MassConcentration(100, .milligramsPerMilliliter)
    let target = MassConcentration(100, .microgramsPerMilliliter)

    /// 100 mg/mL is 100,000 ug/mL, so 1000-fold: 10 mL / 1000 = 10 uL.
    @Test func stockVolume() throws {
        let done = try Dilution.stockVolume(
            stock: stock, target: target, finalVolume: Volume(10, .milliliters))
        #expect(close(done.output.stockVolume, Volume(10, .microliters)))
        #expect(close(done.output.diluentVolume, Volume(9.99, .milliliters)))
        #expect(done.record.kind == .dilution)
        #expect(done.record.formula == Formula.dilutionStockVolume)
        #expect(done.record.inputs.map(\.field) == [.stockConcentration, .targetConcentration, .finalVolume])
        #expect(done.record.inputs.first?.value == .massConcentration(stock))
        #expect(done.record.results.map(\.field) == [.stockVolume, .diluentVolume])
        #expect(done.record.warnings.isEmpty)
    }

    /// 5 uL of 10 mM in 200 uL: 10 x 5 / 200 = 0.25 mM.
    @Test func finalConcentration() throws {
        let done = try Dilution.finalConcentration(
            stock: MolarConcentration(10, .millimolar), stockVolume: Volume(5, .microliters),
            finalVolume: Volume(200, .microliters))
        #expect(close(done.output, MolarConcentration(0.25, .millimolar)))
    }

    /// 2 uL of 10 mM brought to 100 uM: 100-fold, so 200 uL.
    @Test func finalVolume() throws {
        let done = try Dilution.finalVolume(
            stock: MolarConcentration(10, .millimolar), stockVolume: Volume(2, .microliters),
            target: MolarConcentration(100, .micromolar))
        #expect(close(done.output, Volume(200, .microliters)))
    }

    /// "Hundred-x amp for ten mils": 10 mL / 100 = 100 uL.
    @Test func foldStock() throws {
        let done = try Dilution.stockVolume(
            stock: FoldConcentration(100, .fold), target: FoldConcentration(1, .fold),
            finalVolume: Volume(10, .milliliters))
        #expect(close(done.output.stockVolume, Volume(100, .microliters)))
    }

    @Test func equalConcentrationsNeedNoDiluent() throws {
        // The same strength in two units must not trip the "stronger than stock" check.
        let done = try Dilution.stockVolume(
            stock: MolarConcentration(0.3, .millimolar), target: MolarConcentration(300, .micromolar),
            finalVolume: Volume(1, .milliliters))
        #expect(done.output.diluentVolume == Volume(0, .liters))
        #expect(done.record.warnings.isEmpty)
    }

    /// 0.1 + 0.2 is slightly more than 0.3 once stored, so this leaves a speck of diluent
    /// that nobody could pipette. It must count as none, with no warning.
    @Test func roundingDoesNotLeaveASpeckOfDiluent() throws {
        let stock = MolarConcentration(0.1 + 0.2, .millimolar)
        let done = try Dilution.stockVolume(
            stock: stock, target: MolarConcentration(0.3, .millimolar), finalVolume: Volume(1, .milliliters))
        #expect(stock > MolarConcentration(0.3, .millimolar))
        #expect(done.output.diluentVolume == Volume(0, .liters))
        #expect(done.record.warnings.isEmpty)
    }

    @Test func refusesATargetStrongerThanTheStock() {
        #expect(throws: CalculationError.targetExceedsStock) {
            try Dilution.stockVolume(stock: target, target: stock, finalVolume: Volume(1, .milliliters))
        }
        #expect(throws: CalculationError.targetExceedsStock) {
            try Dilution.finalVolume(stock: target, stockVolume: Volume(1, .milliliters), target: stock)
        }
        #expect(throws: CalculationError.partExceedsWhole(part: .stockVolume, whole: .finalVolume)) {
            try Dilution.finalConcentration(
                stock: stock, stockVolume: Volume(2, .milliliters), finalVolume: Volume(1, .milliliters))
        }
    }

    @Test(arguments: badNumbers) func refusesBadInput(value: Double) {
        let volume = Volume(1, .milliliters)
        let bad = MassConcentration(value, .gramsPerLiter)
        expectRejected(value, .stockConcentration) {
            _ = try Dilution.stockVolume(stock: bad, target: target, finalVolume: volume)
        }
        expectRejected(value, .targetConcentration) {
            _ = try Dilution.stockVolume(stock: stock, target: bad, finalVolume: volume)
        }
        expectRejected(value, .finalVolume) {
            _ = try Dilution.stockVolume(stock: stock, target: target, finalVolume: Volume(value, .liters))
        }
    }

    @Test func warnsAboutTinyVolumesAndTheThresholdCanChange() throws {
        // 100 uL at 1000-fold needs 0.1 uL.
        func run(_ settings: PipettingSettings) throws -> [CalculationWarning] {
            try Dilution.stockVolume(
                stock: stock, target: target, finalVolume: Volume(100, .microliters),
                pipetting: settings
            ).record.warnings
        }
        let warnings = try run(.appDefault)
        #expect(warnings.count == 1)
        guard case .smallVolume(let field, _, let volume, let threshold)? = warnings.first else {
            Issue.record("expected a small volume warning")
            return
        }
        #expect(field == .stockVolume)
        #expect(close(volume, Volume(0.1, .microliters)))
        #expect(threshold == PipettingSettings.appDefault.smallestVolume)
        #expect(try run(PipettingSettings(smallestVolume: Volume(0.05, .microliters))).isEmpty)
    }

    @Test func overflowIsAnErrorNotInfinity() {
        #expect(throws: CalculationError.notFinite(.finalVolume)) {
            try Dilution.finalVolume(
                stock: MolarConcentration(1e300, .molar), stockVolume: Volume(1e200, .liters),
                target: MolarConcentration(1e-300, .molar))
        }
    }
}

@Suite struct WorkingConcentrationTests {
    let lexicon: LabLexicon
    init() throws { lexicon = try LabLexicon.bundled() }

    private func term(_ name: String) throws -> Term {
        try #require(lexicon.terms(matching: name).first)
    }

    /// Kanamycin: 50 ug/mL from a 50 mg/mL stock is 1000-fold, so 500 mL needs 500 uL.
    @Test func kanamycin() throws {
        let done = try WorkingConcentration.stockVolume(
            for: term("kan"), stock: MassConcentration(50, .milligramsPerMilliliter),
            finalVolume: Volume(500, .milliliters))
        #expect(close(done.output.stockVolume, Volume(500, .microliters)))
        #expect(done.record.kind == .workingConcentration)
        #expect(done.record.inputs.contains { $0.name == "kanamycin" && $0.source != nil })
    }

    @Test func theCallerCanOverrideTheTarget() throws {
        let done = try WorkingConcentration.stockVolume(
            for: term("amp"), stock: MassConcentration(100, .milligramsPerMilliliter),
            target: MassConcentration(50, .microgramsPerMilliliter), finalVolume: Volume(10, .milliliters))
        #expect(close(done.output.stockVolume, Volume(5, .microliters)))
    }

    @Test func everyPresetIsInTheLexiconAndCited() throws {
        #expect(AntibioticPreset.all.count == 7)
        for preset in AntibioticPreset.all {
            #expect(try term(preset.reagent).category == .antibiotic)
            #expect(!preset.source.isEmpty)
        }
        #expect(AntibioticPreset.all.first { $0.reagent == "gentamicin" }?.suggestedStock == nil)
    }

    @Test func refusesAReagentWithNoPreset() {
        #expect(throws: CalculationError.noPreset(reagent: "IPTG")) {
            try WorkingConcentration.stockVolume(
                for: term("IPTG"), stock: MassConcentration(1, .gramsPerLiter),
                finalVolume: Volume(1, .milliliters))
        }
    }
}
