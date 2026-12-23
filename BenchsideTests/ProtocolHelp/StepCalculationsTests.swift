import Foundation
import Testing

@testable import Benchside

/// Made-up lines, checked by hand. None of them is from a real protocol.
@Suite struct StepCalculationsTests {
    private static func find(_ text: String) -> [StepCalculation] { StepCalculations.find(in: ProtocolStep(name: "Step A", notes: text)) }
    private static func fold(_ value: Double) -> RecordedValue { FoldConcentration(value, .fold).recorded }

    @Test(arguments: [
        ("Dilute sample A 1:100 in water.", StepCalculation(tool: .dilution, known: [.stockConcentration: fold(100), .targetConcentration: fold(1)])),
        // Four parts or five? People differ.
        ("Dilute sample A 1:4 in water.", StepCalculation(tool: .dilution)),
        ("Dilute sample A 1:500 to 1:1000.", StepCalculation(tool: .dilution)),
        ("Dilute sample A to 10 mM.", StepCalculation(tool: .dilution, known: [.targetConcentration: MolarConcentration(10, .millimolar).recorded])),
        ("Dilute dye B to 5× final.", StepCalculation(tool: .dilution, known: [.targetConcentration: fold(5)])),
        ("Dilute sample A to 0, 0.5 and 1 mg/mL.", StepCalculation(tool: .dilution)),
        ("Make 500 mL of 50 mM salt A.", StepCalculation(tool: .molarity, known: [
            .concentration: MolarConcentration(50, .millimolar).recorded, .volume: Volume(500, .milliliters).recorded])),
        ("Example for 1 L of 50 mM salt A: 6 g.", StepCalculation(tool: .molarity)),
        ("Prepare a 2-fold serial dilution.", StepCalculation(tool: .serialDilution, known: [.dilutionFactor: DilutionFactor(2, .fold).recorded])),
        ("Use a 5-point 10-fold dilution series.", StepCalculation(tool: .serialDilution, known: [
            .dilutionFactor: DilutionFactor(10, .fold).recorded, .wellCount: .count(5)])),
        ("Make a master mix for all tubes.", StepCalculation(tool: .masterMix)),
        ("Set up a 20 µL reaction.", StepCalculation(tool: .masterMix)),
        ("Pour a 1% agarose gel.", StepCalculation(tool: .gel, known: [.percent: PercentWeightVolume(1, .percent).recorded])),
        ("Pour a 1.5 to 2% agarose gel.", StepCalculation(tool: .gel)),
        ("Spin at 12,000 × g for 1 min.", StepCalculation(tool: .speed, known: [.force: CentrifugalForce(12000, .timesGravity).recorded])),
        ("Spin at 200 to 300 x g.", StepCalculation(tool: .speed)),
        ("Spin at 4000 rpm.", StepCalculation(tool: .force, known: [.speed: RotationalSpeed(4000, .rpm).recorded])),
        ("Count the cells.", StepCalculation(tool: .cellCount)),
        ("Mix 1:1 with trypan blue.", StepCalculation(tool: .cellCount, known: [.dilutionFactor: DilutionFactor(2, .fold).recorded])),
        ("Count colonies.", StepCalculation(tool: .colonies)),
        ("Split the cells 1:5.", StepCalculation(tool: .split, known: [.splitRatio: DilutionFactor(5, .fold).recorded])),
        ("Seed cells in 100 µL per well.", StepCalculation(tool: .seeding, known: [.finalVolume: Volume(100, .microliters).recorded])),
        ("Dilute to OD600 of 0.1.", StepCalculation(tool: .targetOpticalDensity, known: [.targetOpticalDensity: OpticalDensity(0.1, .od600).recorded])),
        ("Read the A260.", StepCalculation(tool: .dnaConcentration)),
    ])
    func finds(text: String, expected: StepCalculation) { #expect(Self.find(text) == [expected]) }

    @Test(arguments: [
        "Add the diluted sample.", "Do not dilute the sample.", "Dilute it in a cup of water.", "Bring to about 5 × 10⁵ per mL.",
        "Mix with 2× master mix.", "Shake at 200 rpm.", "Shake the pellet at 200 rpm.", "The ratio is 1:1.", "Plate the seeds.",
        "Count the floating discs.", "Record the split ratio.", "Split touching objects.", "Insert the comb.", "Weigh the bag.",
        "Mix the reaction mixture.", "About 3:1 for a single insert.", "Look at it with a 10× lens.", "Digest with enzyme A.",
        "Water boils at 100 °C.", "F = 5 × g.", "Dissolve in 1 L of water.", "Harvest dry seeds.",
        "Plate the cells.", "Wash with 70% ethanol.",
    ])
    func leavesTheRestAlone(text: String) { #expect(Self.find(text).isEmpty) }

    @Test func atMostTwo() {
        #expect(Self.find("Spin at 300 × g. Count the cells. Dilute to 5 mM. Pour a 1% agarose gel.").map(\.tool) == [.speed, .cellCount])
    }

    @Test func numbersThatDisagreeAreLeftOut() {
        #expect(Self.find("Spin at 300 × g. Spin at 500 × g.") == [StepCalculation(tool: .speed)])
        // The saved one was checked by somebody.
        let saved = ProtocolStep(name: "Spin", notes: "Spin at 300 × g. Spin at 500 × g.", speed: .force(CentrifugalForce(500, .timesGravity)))
        #expect(StepCalculations.find(in: saved) == [StepCalculation(tool: .speed, known: [.force: CentrifugalForce(500, .timesGravity).recorded])])
    }
}
