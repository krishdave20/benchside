import Testing

@testable import Benchside

@Suite struct AbsorbanceTests {
    /// 0.25 x 50 x 20 = 250 ug/mL. 0.25/0.135 = 1.851852, 0.25/0.12 = 2.083333.
    @Test func doubleStrandedDNA() throws {
        let done = try AbsorbanceConcentration.nucleicAcid(
            .dsDNA, a260: Absorbance(0.25, .au), a280: Absorbance(0.135, .au), a230: Absorbance(0.12, .au),
            dilution: DilutionFactor(20, .fold))
        let out = done.output.estimatedValue
        #expect(close(out.concentration, MassConcentration(250, .nanogramsPerMicroliter)))
        #expect(try close(#require(out.ratio260to280), 1.8518519))
        #expect(try close(#require(out.ratio260to230), 2.0833333))
        #expect(done.record.results.first?.isEstimate == true)
    }

    @Test func pathLengthAndKindMatter() throws {
        let short = try AbsorbanceConcentration.nucleicAcid(
            .ssRNA, a260: Absorbance(0.1, .au), pathLength: Length(1, .millimeters)).output.estimatedValue
        #expect(close(short.concentration, MassConcentration(40, .microgramsPerMilliliter)))
        #expect(short.ratio260to280 == nil)
    }

    /// 0.66 / 1.32 = 0.5 mg/mL.
    @Test func protein() throws {
        let done = try AbsorbanceConcentration.protein(
            a280: Absorbance(0.66, .au), coefficient: MassExtinction(1.32, .milliliterPerMilligramCentimeter))
        #expect(close(done.output.estimatedValue, MassConcentration(0.5, .milligramsPerMilliliter)))
    }

    @Test(arguments: badNumbers) func refusesBadInput(value: Double) {
        let one = Absorbance(1, .au)
        let bad = Absorbance(value, .au)
        expectRejected(value, .a260) { _ = try AbsorbanceConcentration.nucleicAcid(.dsDNA, a260: bad) }
        expectRejected(value, .a280) { _ = try AbsorbanceConcentration.nucleicAcid(.dsDNA, a260: one, a280: bad) }
        expectRejected(value, .a230) { _ = try AbsorbanceConcentration.nucleicAcid(.dsDNA, a260: one, a230: bad) }
        expectRejected(value, .extinctionCoefficient) {
            _ = try AbsorbanceConcentration.protein(
                a280: one, coefficient: MassExtinction(value, .milliliterPerMilligramCentimeter))
        }
    }
}

@Suite struct NucleicAcidAmountTests {
    /// The size 1000 rows of the Thermo Fisher table: 1.65, 3.29 and 3.12 pmol, 9.91e11 molecules.
    @Test(arguments: [(NucleicAcid.dsDNA, 1.65), (.ssDNA, 3.29), (.ssRNA, 3.12)])
    func thermoTable(kind: NucleicAcid, picomoles: Double) throws {
        let out = try NucleicAcidAmount.moles(
            mass: Mass(1, .micrograms), length: SequenceLength(1, .kilobases), kind: kind).output.estimatedValue
        #expect(abs(out.amount.value(in: .picomoles) - picomoles) < 0.005)
        if kind == .dsDNA {
            #expect(abs(out.copies / 1e11 - 9.91) < 0.005)
        }
    }

    @Test(arguments: badNumbers) func refusesBadInput(value: Double) {
        expectRejected(value, .dnaMass) {
            _ = try NucleicAcidAmount.moles(mass: Mass(value, .grams), length: SequenceLength(1, .bases), kind: .dsDNA)
        }
        expectRejected(value, .sequenceLength) {
            _ = try NucleicAcidAmount.moles(mass: Mass(1, .grams), length: SequenceLength(value, .bases), kind: .dsDNA)
        }
    }
}

@Suite struct LigationAndDigestTests {
    /// Promega's example: 100 ng x 0.5 kb / 3 kb x 3 = 50 ng.
    @Test func ligation() throws {
        let done = try Ligation.insertMass(
            vectorMass: Mass(100, .nanograms), vectorLength: SequenceLength(3, .kilobases),
            insertLength: SequenceLength(500, .bases), insertsPerVector: 3)
        #expect(close(done.output, Mass(50, .nanograms)))
    }

    @Test(arguments: badNumbers) func ligationRefusesBadInput(value: Double) {
        let kb = SequenceLength(1, .kilobases)
        let ng = Mass(1, .nanograms)
        expectRejected(value, .vectorMass) {
            _ = try Ligation.insertMass(vectorMass: Mass(value, .grams), vectorLength: kb, insertLength: kb, insertsPerVector: 1)
        }
        expectRejected(value, .vectorLength) {
            _ = try Ligation.insertMass(vectorMass: ng, vectorLength: SequenceLength(value, .bases), insertLength: kb, insertsPerVector: 1)
        }
        expectRejected(value, .insertLength) {
            _ = try Ligation.insertMass(vectorMass: ng, vectorLength: kb, insertLength: SequenceLength(value, .bases), insertsPerVector: 1)
        }
        expectRejected(value, .molarRatio) {
            _ = try Ligation.insertMass(vectorMass: ng, vectorLength: kb, insertLength: kb, insertsPerVector: value)
        }
    }

    let ecoRI = EnzymeAddition(
        name: "EcoRI", activity: EnzymeActivity(20, .units), stock: ActivityConcentration(20, .unitsPerMicroliter))

    /// 1 ug at 250 ng/uL is 4 uL. 10X buffer is 5 uL. 20 U is 1 uL. Water is 50 - 10 = 40 uL.
    @Test func digest() throws {
        let out = try RestrictionDigest.plan(
            dnaMass: Mass(1, .micrograms), dnaConcentration: MassConcentration(250, .nanogramsPerMicroliter),
            enzymes: [ecoRI], buffer: FoldConcentration(10, .fold), totalVolume: Volume(50, .microliters)).output
        #expect(close(out.dna, Volume(4, .microliters)))
        #expect(close(out.buffer, Volume(5, .microliters)))
        #expect(try close(#require(out.enzymes.first?.volume), Volume(1, .microliters)))
        #expect(close(out.water, Volume(40, .microliters)))
    }

    @Test(arguments: badNumbers) func digestNamesTheBadEnzymeNumber(value: Double) {
        func run(_ enzyme: EnzymeAddition) throws {
            _ = try RestrictionDigest.plan(
                dnaMass: Mass(1, .micrograms), dnaConcentration: MassConcentration(250, .nanogramsPerMicroliter),
                enzymes: [enzyme], buffer: FoldConcentration(10, .fold), totalVolume: Volume(50, .microliters))
        }
        expectRejected(value, .stockConcentration) {
            try run(EnzymeAddition(
                name: "EcoRI", activity: EnzymeActivity(20, .units),
                stock: ActivityConcentration(value, .unitsPerMicroliter)))
        }
        expectRejected(value, .enzymeActivity) {
            try run(EnzymeAddition(
                name: "EcoRI", activity: EnzymeActivity(value, .units),
                stock: ActivityConcentration(20, .unitsPerMicroliter)))
        }
    }

    @Test func digestRefusesWhatDoesNotFit() {
        #expect(throws: CalculationError.partExceedsWhole(part: .components, whole: .totalVolume)) {
            try RestrictionDigest.plan(
                dnaMass: Mass(5, .micrograms), dnaConcentration: MassConcentration(50, .nanogramsPerMicroliter),
                enzymes: [ecoRI], buffer: FoldConcentration(10, .fold), totalVolume: Volume(50, .microliters))
        }
        #expect(throws: CalculationError.emptyList(.enzymes)) {
            try RestrictionDigest.plan(
                dnaMass: Mass(1, .micrograms), dnaConcentration: MassConcentration(50, .nanogramsPerMicroliter),
                enzymes: [], buffer: FoldConcentration(10, .fold), totalVolume: Volume(50, .microliters))
        }
        #expect(throws: CalculationError.targetExceedsStock) {
            try RestrictionDigest.plan(
                dnaMass: Mass(1, .micrograms), dnaConcentration: MassConcentration(500, .nanogramsPerMicroliter),
                enzymes: [ecoRI], buffer: FoldConcentration(0.5, .fold), totalVolume: Volume(50, .microliters))
        }
    }
}

@Suite struct PrimerTests {
    /// M13 forward (-20). 9 of 17 bases are G or C.
    @Test func sequenceFacts() throws {
        let primer = try DNASequence("gta aaa cga cgg cca gt")
        #expect(primer.letters == "GTAAAACGACGGCCAGT")
        #expect(primer.count == 17)
        #expect(close(primer.gcPercent, 100.0 * 9 / 17))
        #expect(primer.reverseComplement.letters == "ACTGGCCGTCGTTTTAC")
        #expect(!primer.isSelfComplementary)
        #expect(try DNASequence("CGCGAATTCGCG").isSelfComplementary)
    }

    @Test func refusesLettersThatAreNotBases() {
        #expect(throws: CalculationError.invalidBase("N", position: 3)) { try DNASequence("ACN") }
        #expect(throws: CalculationError.invalidBase("U", position: 2)) { try DNASequence("AUG") }
        #expect(throws: CalculationError.emptyList(.sequence)) { try DNASequence("  ") }
    }

    /// Worked by hand from Table 2 of SantaLucia 1998, 50 mM sodium, 0.5 uM total strand.
    /// dH = -136.0 + 0.1 + 2.3 = -133.6 kcal/mol
    /// dS = -362.0 - 2.8 + 4.1 - 17.639 (salt) = -378.339 cal/(K mol)
    /// R ln(CT/4) = 1.987 x ln(1.25e-7) = -31.583
    /// 133600 / 409.922 - 273.15 = 52.77 C
    @Test func meltingTemperature() throws {
        let done = try PrimerMelting.temperature(
            of: DNASequence("GTAAAACGACGGCCAGT"), totalStrands: MolarConcentration(0.5, .micromolar),
            sodium: MolarConcentration(50, .millimolar))
        #expect(abs(done.output.estimatedValue.value(in: .celsius) - 52.766) < 0.002)
        #expect(done.output.basis == .nearestNeighbor)
        #expect(done.record.warnings.isEmpty)
    }

    /// dH = -101.4 + 0.2 = -101.2. dS = -266.8 - 5.6 - 1.4 - 12.127 = -285.927.
    /// Self-complementary, so CT is not divided by 4: R ln(5e-7) = -28.829. Tm = 48.37 C
    @Test func selfComplementaryOligo() throws {
        let done = try PrimerMelting.temperature(
            of: DNASequence("CGCGAATTCGCG"), totalStrands: MolarConcentration(0.5, .micromolar),
            sodium: MolarConcentration(50, .millimolar))
        #expect(abs(done.output.estimatedValue.value(in: .celsius) - 48.370) < 0.002)
    }

    /// A duplex and its reverse complement are the same molecule.
    @Test func bothStrandsMeltTogether() throws {
        for letters in ["GTAAAACGACGGCCAGT", "CAGGAAACAGCTATGAC", "TTTTTTTTTTGGGGG"] {
            let strand = try DNASequence(letters)
            func tm(_ s: DNASequence) throws -> Double {
                try PrimerMelting.temperature(
                    of: s, totalStrands: MolarConcentration(0.5, .micromolar), sodium: MolarConcentration(50, .millimolar)
                ).output.estimatedValue.value(in: .celsius)
            }
            #expect(try close(tm(strand), tm(strand.reverseComplement)))
        }
    }

    @Test func saltOutsideTheFitIsFlagged() throws {
        let done = try PrimerMelting.temperature(
            of: DNASequence("GTAAAACGACGGCCAGT"), totalStrands: MolarConcentration(0.5, .micromolar),
            sodium: MolarConcentration(5, .millimolar))
        #expect(done.record.warnings == [.outsideModelRange(.sodium)])
    }

    @Test func aSingleBaseHasNoNeighbors() throws {
        let one = try DNASequence("A")
        #expect(throws: CalculationError.sequenceTooShort) {
            try PrimerMelting.temperature(
                of: one, totalStrands: MolarConcentration(1, .micromolar), sodium: MolarConcentration(50, .millimolar))
        }
    }

    @Test(arguments: badNumbers) func refusesBadInput(value: Double) throws {
        let primer = try DNASequence("GTAAAACGACGGCCAGT")
        let good = MolarConcentration(1, .micromolar)
        let bad = MolarConcentration(value, .molar)
        expectRejected(value, .strandConcentration) { _ = try PrimerMelting.temperature(of: primer, totalStrands: bad, sodium: good) }
        expectRejected(value, .sodium) { _ = try PrimerMelting.temperature(of: primer, totalStrands: good, sodium: bad) }
        expectRejected(value, .amount) { _ = try PrimerResuspension.volume(amount: Amount(value, .moles), target: good) }
        expectRejected(value, .targetConcentration) { _ = try PrimerResuspension.volume(amount: Amount(1, .nanomoles), target: bad) }
    }

    /// 25 nmol at 100 uM: 25e-9 / 100e-6 = 250 uL.
    @Test func resuspension() throws {
        let done = try PrimerResuspension.volume(amount: Amount(25, .nanomoles), target: MolarConcentration(100, .micromolar))
        #expect(close(done.output, Volume(250, .microliters)))
    }
}
