import Foundation
import Testing

@testable import Lexicon

@Suite struct BundledDataTests {
    let lexicon: LabLexicon

    init() throws {
        lexicon = try LabLexicon.bundled()
    }

    @Test func fileHasAVersion() {
        #expect(lexicon.version.split(separator: ".").count == 3)
    }

    @Test func canonicalFormsAreUnique() {
        let names = lexicon.terms.map { normalizedKey($0.canonical) }
        #expect(Set(names).count == names.count)
    }

    /// The seed list from docs/PLAN.md, under "Lexicon".
    @Test(arguments: [
        "ampicillin", "kanamycin", "chloramphenicol", "tetracycline", "gentamicin",
        "spectinomycin", "carbenicillin", "IPTG", "X-gal", "arabinose", "aTc", "Tris", "EDTA",
        "TAE", "TBE", "PBS", "SDS", "LB", "SOC", "agarose", "glycerol", "DMSO", "DTT",
        "beta-mercaptoethanol", "Taq", "Q5", "Phusion", "DpnI", "T4 ligase", "Gibson",
        "miniprep", "midiprep", "E. coli", "DH5-alpha", "BL21", "Top10", "MG1655", "S. aureus",
        "P. aeruginosa", "thermocycler", "nanodrop", "plate reader", "centrifuge",
        "biosafety cabinet", "incubator", "uL", "mL", "L", "ug", "mg", "g", "ng", "M", "mM",
        "uM", "nM", "OD600", "rpm", "rcf", "g-force", "spin", "vortex", "aliquot", "plate",
        "streak", "induce", "transform", "incubate", "resuspend", "denature", "anneal",
        "extend", "elute", "wash",
    ])
    func planVocabularyIsPresent(name: String) {
        #expect(!lexicon.terms(matching: name).isEmpty)
    }

    @Test func everyTermHasAToolkit() {
        for term in lexicon.terms {
            #expect(!term.toolkits.isEmpty, "\(term.canonical)")
        }
    }

    @Test(arguments: [Toolkit.core, .molecular, .microbialCulture, .cellCulture])
    func phaseZeroToolkitsHaveTerms(toolkit: Toolkit) {
        #expect(lexicon.terms.filter { $0.toolkits.contains(toolkit) }.count >= 10)
    }

    @Test func everyWeightAndDefinitionCitesASource() {
        for term in lexicon.terms {
            for form in term.chemicalForms {
                #expect(form.source.hasPrefix("PubChem CID "), "\(term.canonical): \(form.name)")
            }
            if let definition = term.definition {
                #expect(!definition.text.isEmpty && !definition.source.isEmpty)
            }
        }
    }

    /// These have no single weight, so a number here would be wrong.
    @Test(arguments: ["gentamicin", "agarose", "LB", "SOC", "TAE", "TBE", "PBS"])
    func mixturesHaveNoWeight(name: String) throws {
        let term = try #require(lexicon.terms(matching: name).first)
        #expect(term.chemicalForms.isEmpty)
    }

    @Test func weightIsOnlyAutomaticWhenThereIsOneForm() throws {
        let iptg = try #require(lexicon.terms(matching: "IPTG").first)
        #expect(iptg.molecularWeight == MolecularWeight(gramsPerMole: 238.30))

        // Kanamycin base is 484.5 and the sulfate is 582.6. The caller has to pick.
        let kanamycin = try #require(lexicon.terms(matching: "kan").first)
        #expect(kanamycin.chemicalForms.count == 2)
        #expect(kanamycin.molecularWeight == nil)
    }
}
