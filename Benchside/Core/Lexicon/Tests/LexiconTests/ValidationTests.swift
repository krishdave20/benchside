import Foundation
import Testing

@testable import Lexicon

@Suite struct ValidationTests {
    private func term(_ name: String, forms: [ChemicalForm] = [], toolkits: Set<Toolkit> = [.core]) -> Term {
        Term(canonical: name, category: .reagent, toolkits: toolkits, chemicalForms: forms)
    }

    @Test func rejectsDuplicatesThatDifferOnlyInCase() {
        #expect(throws: LexiconError.duplicateCanonical("x gal")) {
            try LabLexicon(version: "1.0.0", terms: [term("X-Gal"), term("x gal")])
        }
    }

    @Test func rejectsABlankName() {
        #expect(throws: LexiconError.blankText(term: " ")) {
            try LabLexicon(version: "1.0.0", terms: [term(" ")])
        }
    }

    @Test func rejectsATermWithNoToolkit() {
        #expect(throws: LexiconError.noToolkit(term: "a")) {
            try LabLexicon(version: "1.0.0", terms: [term("a", toolkits: [])])
        }
    }

    @Test(arguments: [0, -1, Double.nan, Double.infinity])
    func rejectsImpossibleWeights(value: Double) {
        let form = ChemicalForm(
            name: "a", molecularWeight: MolecularWeight(gramsPerMole: value), source: "s")
        #expect(throws: LexiconError.invalidWeight(term: "a")) {
            try LabLexicon(version: "1.0.0", terms: [term("a", forms: [form])])
        }
    }

    @Test func rejectsAnUncitedWeight() {
        let form = ChemicalForm(
            name: "a", molecularWeight: MolecularWeight(gramsPerMole: 1), source: " ")
        #expect(throws: LexiconError.missingSource(term: "a")) {
            try LabLexicon(version: "1.0.0", terms: [term("a", forms: [form])])
        }
    }

    @Test func rejectsAFileFormatItDoesNotKnow() {
        let data = Data(#"{"schemaVersion": 99, "version": "1.0.0", "terms": []}"#.utf8)
        #expect(throws: LexiconError.unsupportedSchema(99)) {
            try LabLexicon(data: data)
        }
    }

    @Test func optionalFieldsMayBeLeftOut() throws {
        let json = """
            {"schemaVersion": 1, "version": "1.0.0", "terms": [
              {"canonical": "a", "category": "reagent", "toolkits": ["core"]}
            ]}
            """
        let lexicon = try LabLexicon(data: Data(json.utf8))
        let only = try #require(lexicon.terms.first)
        #expect(only.definition == nil)
        #expect(only.molecularWeight == nil)
        #expect(only.priority == .normal)
        #expect(only.spokenVariants.isEmpty && only.biasPhrases.isEmpty)
    }
}
