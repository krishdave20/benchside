import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Which saved bottles count as what a protocol lists. A wrong one is worse than none.
@Suite struct MaterialMatcherTests {
    private let lexicon: LabLexicon

    init() throws { lexicon = try LabLexicon.bundled() }

    private func matches(_ name: String, stated: RecordedValue? = nil, notes: String = "", _ bottle: String, _ number: Double, _ unit: LabelConcentration.Unit) throws -> Bool {
        let stock = Stock(name: bottle, concentration: try LabelConcentration(number, unit))
        let matcher = MaterialMatcher(stocks: [stock], lexicon: lexicon)
        return matcher.bottles(for: Material(name: name, concentration: stated, notes: notes)) == [stock]
    }

    @Test(arguments: [
        ("Kanamycin", "kan", 50, .milligramsPerMilliliter),
        ("Kanamycin 50 mg/mL", "kan", 50, .milligramsPerMilliliter),
        // The same strength under another name.
        ("Kanamycin 50 mg/mL", "kan", 50, .microgramsPerMicroliter),
        ("Kanamycin 50 mg/mL", "kan", 50000, .microgramsPerMilliliter),
        ("10x TBE", "TBE", 10, .fold), ("TBE (10×)", "10X TBE", 10, .fold), ("TBE", "10X TBE", 10, .fold),
        ("70% ethanol", "Ethanol", 70, .percentVolumeVolume), ("Ethanol, 70% (v/v)", "ethanol 70%", 70, .percentVolumeVolume),
        ("10% SDS", "SDS", 10, .percentWeightVolume),
        ("0.5 M EDTA, pH 8.0", "EDTA pH 8.0", 500, .millimolar),
        ("Tris-HCl", "tris HCl", 1, .molar), ("Tris base", "Tris base", 1, .molar), ("Tris-HCl pH 8.0", "Tris-HCl, pH 8.0", 1, .molar),
        ("MgCl₂", "MgCl2", 25, .millimolar), ("Magnesium chloride", "MgCl2", 25, .millimolar),
        ("PBS", "PBS", 1, .fold), ("PBS (+)", "PBS (+)", 1, .fold), ("RNase A", "RNase-A", 10, .milligramsPerMilliliter),
    ] as [(String, String, Double, LabelConcentration.Unit)])
    func fits(material: String, bottle: String, number: Double, unit: LabelConcentration.Unit) throws {
        #expect(try matches(material, bottle, number, unit))
    }

    @Test(arguments: [
        // Another chemical, or another form of it.
        ("Tris-HCl", "Tris base", 1, .molar), ("Tris base", "Tris-HCl", 1, .molar), ("Tris", "Tris-HCl", 1, .molar), ("Tris", "Tris base", 1, .molar),
        ("MgCl2", "MgSO4", 1, .molar), ("Magnesium chloride", "Magnesium sulfate", 1, .molar), ("NaCl", "KCl", 1, .molar),
        ("Trypsin", "Trypsin-EDTA", 1, .fold), ("LB plates", "LB agar", 1, .fold), ("RNase A", "DNase I", 1, .milligramsPerMilliliter),
        ("NAD+", "NADH", 1, .millimolar), ("PBS (+)", "PBS (-)", 1, .fold), ("PBS", "PBS (-)", 1, .fold),
        // Another strength.
        ("70% ethanol", "Ethanol", 100, .percentVolumeVolume), ("Ethanol 100%", "70% ethanol", 70, .percentVolumeVolume),
        ("10x TBE", "TBE", 1, .fold), ("1× PBS", "PBS", 10, .fold), ("Kanamycin 50 µg/mL", "kan", 50, .milligramsPerMilliliter),
        ("10% SDS", "SDS", 20, .percentWeightVolume), ("5% (w/v) sucrose", "Sucrose", 5, .percentVolumeVolume),
        // mg/mL and mM can't be compared without a molecular weight.
        ("100 mM IPTG", "IPTG", 24, .milligramsPerMilliliter),
        // A label that says two things.
        ("10x TBE", "10x TBE", 1, .fold),
        // Close, and not the same.
        ("Tris-HCl pH 8.0", "Tris-HCl pH 7.5", 1, .molar), ("Buffer 1.5", "Buffer 15", 1, .fold), ("Buffer P1", "Buffer P2", 1, .fold),
        ("TAE", "TBE", 10, .fold), ("Kanamycin", "Kanamycin plasmid prep", 50, .nanogramsPerMicroliter), ("TAE or TBE buffer", "TAE", 1, .fold),
        ("LB with the right antibiotic", "LB", 1, .fold), ("1 N NaOH", "NaOH", 1, .molar), ("5 to 10% glycerol", "glycerol", 10, .percentVolumeVolume),
        ("1:10 iodine", "iodine", 10, .fold), ("Plasmid", "Plasmid 14", 100, .nanogramsPerMicroliter), ("10x", "10x", 10, .fold),
    ] as [(String, String, Double, LabelConcentration.Unit)])
    func refuses(material: String, bottle: String, number: Double, unit: LabelConcentration.Unit) throws {
        #expect(try !matches(material, bottle, number, unit))
    }

    /// The strength can also stand in the field for it.
    @Test func theFieldCounts() throws {
        let ten = FoldConcentration(10, .fold).recorded
        #expect(try matches("TBE", stated: ten, "TBE", 10, .fold))
        #expect(try !matches("TBE", stated: ten, "TBE", 1, .fold))
        #expect(try !matches("1x TBE", stated: ten, "TBE", 10, .fold))
    }

    @Test func notesCanOnlyRuleOneOut() throws {
        #expect(try !matches("Trypsin-EDTA", notes: "0.05% or 0.25%", "Trypsin-EDTA", 0.5, .percentWeightVolume))
        #expect(try matches("Trypsin-EDTA", notes: "0.05% or 0.25%", "Trypsin-EDTA", 0.25, .percentWeightVolume))
        #expect(try matches("SOC", notes: "Warm 1 mL to 37 °C", "SOC medium", 1, .fold))
        #expect(try matches("Extraction buffer", notes: "100 mM Tris, 2% CTAB", "Extraction buffer", 2, .fold))
    }

    @Test func severalAreAllShown() throws {
        let stocks = try [10, 1].map { Stock(name: "PBS", concentration: try LabelConcentration($0, .fold)) }
        let matcher = MaterialMatcher(stocks: stocks, lexicon: lexicon)
        #expect(matcher.bottles(for: Material(name: "PBS")) == stocks)
        #expect(matcher.bottles(for: Material(name: "1x PBS")) == [stocks[1]])
    }
}
