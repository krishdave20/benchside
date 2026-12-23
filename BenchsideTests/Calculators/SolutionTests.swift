import Lexicon
import Testing

@testable import Benchside

@Suite struct MolarityTests {
    let tris = WeighedForm(name: "Tris base", molarMass: MolarMass(121.14, .gramsPerMole))
    let salt = WeighedForm(name: "NaCl", molarMass: MolarMass(58.44, .gramsPerMole))

    /// 0.5 L x 1 mol/L x 121.14 g/mol = 60.57 g.
    @Test func massToWeigh() throws {
        let done = try Molarity.mass(
            of: tris, concentration: MolarConcentration(1, .molar), volume: Volume(500, .milliliters))
        #expect(close(done.output, Mass(60.57, .grams)))
        #expect(done.record.inputs.contains { $0.field == .molarMass && $0.name == "Tris base" })
    }

    /// 5.844 g is 0.1 mol. In 0.25 L that is 0.4 M.
    @Test func concentration() throws {
        let done = try Molarity.concentration(
            of: salt, mass: Mass(5.844, .grams), volume: Volume(250, .milliliters))
        #expect(close(done.output, MolarConcentration(0.4, .molar)))
    }

    /// 10 mg / 238.30 g/mol = 41.9639 umol. At 100 mM that is 419.639 uL.
    @Test func volume() throws {
        let iptg = WeighedForm(name: "IPTG", molarMass: MolarMass(238.30, .gramsPerMole))
        let done = try Molarity.volume(
            of: iptg, mass: Mass(10, .milligrams), concentration: MolarConcentration(100, .millimolar))
        #expect(close(done.output, Volume(419.6391, .microliters), relative: 1e-6))
    }

    @Test func molesEachWay() throws {
        #expect(try close(Molarity.amount(of: salt, mass: Mass(58.44, .milligrams)).output, Amount(1, .millimoles)))
        #expect(try close(Molarity.mass(of: salt, amount: Amount(2, .moles)).output, Mass(116.88, .grams)))
        #expect(try close(
            Molarity.amount(concentration: MolarConcentration(2, .millimolar), volume: Volume(5, .milliliters)).output,
            Amount(10, .micromoles)))
        #expect(try close(
            Molarity.concentration(amount: Amount(10, .micromoles), volume: Volume(5, .milliliters)).output,
            MolarConcentration(2, .millimolar)))
        #expect(try close(
            Molarity.volume(amount: Amount(10, .micromoles), concentration: MolarConcentration(2, .millimolar)).output,
            Volume(5, .milliliters)))
    }

    @Test(arguments: badNumbers) func refusesBadInput(value: Double) {
        let molar = MolarConcentration(1, .molar)
        let liter = Volume(1, .liters)
        expectRejected(value, .molarMass) {
            let bad = WeighedForm(name: "x", molarMass: MolarMass(value, .gramsPerMole))
            _ = try Molarity.mass(of: bad, concentration: molar, volume: liter)
        }
        expectRejected(value, .concentration) {
            _ = try Molarity.volume(of: tris, mass: Mass(1, .grams), concentration: MolarConcentration(value, .molar))
        }
        expectRejected(value, .volume) {
            _ = try Molarity.concentration(of: tris, mass: Mass(1, .grams), volume: Volume(value, .liters))
        }
        expectRejected(value, .mass) {
            _ = try Molarity.amount(of: tris, mass: Mass(value, .grams))
        }
        expectRejected(value, .amount) {
            _ = try Molarity.volume(amount: Amount(value, .moles), concentration: molar)
        }
    }

    @Test func theCallerPicksTheForm() throws {
        let lexicon = try LabLexicon.bundled()
        let kan = try #require(lexicon.terms(matching: "kan").first)
        #expect(throws: CalculationError.chooseForm(reagent: "kanamycin", options: ["kanamycin A base", "sulfate"])) {
            try WeighedForm(term: kan)
        }
        #expect(throws: CalculationError.chooseForm(reagent: "kanamycin", options: ["kanamycin A base", "sulfate"])) {
            try WeighedForm(term: kan, form: "chloride")
        }
        let sulfate = try WeighedForm(term: kan, form: "sulfate")
        #expect(close(sulfate.molarMass, MolarMass(582.6, .gramsPerMole)))
        #expect(sulfate.source == "PubChem CID 441374")

        let iptg = try #require(lexicon.terms(matching: "IPTG").first)
        #expect(try close(WeighedForm(term: iptg).molarMass, MolarMass(238.30, .gramsPerMole)))

        let agarose = try #require(lexicon.terms(matching: "agarose").first)
        #expect(throws: CalculationError.noMolecularWeight(reagent: "agarose")) {
            try WeighedForm(term: agarose)
        }
    }
}

@Suite struct PercentSolutionTests {
    /// 10 percent w/v is 10 g per 100 mL, so 25 g in 250 mL.
    @Test func weightPerVolume() throws {
        let done = try PercentSolution.mass(for: PercentWeightVolume(10, .percent), volume: Volume(250, .milliliters))
        #expect(close(done.output, Mass(25, .grams)))
        let back = try PercentSolution.percent(mass: Mass(25, .grams), volume: Volume(250, .milliliters))
        #expect(close(back.output, PercentWeightVolume(10, .percent)))
    }

    /// 70 percent of 500 mL is 350 mL, plus 150 mL of water.
    @Test func volumePerVolume() throws {
        let done = try PercentSolution.liquidVolume(for: PercentVolumeVolume(70, .percent), volume: Volume(500, .milliliters))
        #expect(close(done.output.stockVolume, Volume(350, .milliliters)))
        #expect(close(done.output.diluentVolume, Volume(150, .milliliters)))
    }

    @Test func refusesOverAHundredPercentLiquid() {
        #expect(throws: CalculationError.overOneHundredPercent) {
            try AgaroseGel.mass(percent: .init(401.5, .percent), volume: .init(60, .milliliters))
        }
        #expect(throws: CalculationError.overOneHundredPercent) {
            try PercentSolution.liquidVolume(for: PercentVolumeVolume(101, .percent), volume: Volume(1, .liters))
        }
    }

    @Test(arguments: badNumbers) func refusesBadInput(value: Double) {
        expectRejected(value, .percent) {
            _ = try PercentSolution.mass(for: PercentWeightVolume(value, .percent), volume: Volume(1, .liters))
        }
        expectRejected(value, .volume) {
            _ = try PercentSolution.liquidVolume(for: PercentVolumeVolume(10, .percent), volume: Volume(value, .liters))
        }
    }

    /// 1.2 g per 100 mL x 60 mL = 0.72 g.
    @Test func agaroseGel() throws {
        let done = try AgaroseGel.mass(percent: PercentWeightVolume(1.2, .percent), volume: Volume(60, .milliliters))
        #expect(close(done.output, Mass(0.72, .grams)))
        #expect(done.record.kind == .agaroseGel)
    }
}
