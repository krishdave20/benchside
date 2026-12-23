import Foundation
import Lexicon
import Testing

@testable import Benchside

@Suite struct ReferenceDataTests {
    let book: Reference

    init() throws { book = try BookFixture.book() }

    @Test func everyFactHasASource() {
        #expect(book.entries.count > 180)
        for entry in book.entries {
            #expect(!entry.facts.isEmpty, "\(entry.id)")
            for fact in entry.facts { #expect(!fact.source.name.isBlank, "\(entry.id)") }
        }
    }

    @Test func hasEveryElement() throws {
        #expect(book.weights.elements.map(\.number) == Array(1...118))
        #expect(book.weights.elements.filter { $0.weight?.interval != nil }.map(\.symbol)
            == ["H", "Li", "B", "C", "N", "O", "Mg", "Si", "S", "Cl", "Ar", "Br", "Tl", "Pb"])
        for element in book.weights.elements {
            guard let weight = element.weight, let interval = weight.interval else { continue }
            // The single value sits in its range, give or take its own rounding.
            let slack = max(weight.uncertainty, 0)
            #expect(weight.value >= interval.lowerBound - slack && weight.value <= interval.upperBound + slack, "\(element.symbol)")
        }
    }

    /// Every published molar mass against the one added up from its formula. A gap means a wrong
    /// formula, a wrong weight, or older atomic weights at the source.
    @Test func publishedMassesMatchTheSums() throws {
        var checked = 0
        var different: Set<String> = []
        for entry in book.entries where entry.kind == .chemical {
            let formula = try #require(entry.formula, "\(entry.name) has no formula")
            let published = try #require(entry.molarMass).baseValue
            let sum = NSDecimalNumber(decimal: try book.weights.molarMass(of: formula).exact).doubleValue
            // Close enough to be the same chemical, and then as printed, to the last digit it gives.
            #expect(abs(published - sum) < 0.1, "\(entry.name): \(published), added up \(sum)")
            let digits = "\(published)".split(separator: ".").last.map(\.count) ?? 0
            if abs(published - sum) > 0.5 * pow(10, -Double(digits)) + 1e-9 { different.insert(entry.name) }
            checked += 1
        }
        #expect(checked > 45)
        #expect(different == Self.knownDifferences)
    }

    /// Off in the last digits PubChem prints, by 0.001 to 0.06 g/mol. The app shows the published one.
    /// A name that leaves or joins this list is a change to look at.
    static let knownDifferences: Set = [
        "DMSO", "DTT", "beta-mercaptoethanol", "boric acid", "potassium hydroxide", "ammonium sulfate", "sodium bicarbonate",
        "magnesium sulfate, anhydrous", "magnesium sulfate, heptahydrate", "copper sulfate, anhydrous",
        "copper sulfate, pentahydrate", "dibasic potassium phosphate, anhydrous", "monobasic potassium phosphate",
    ]

    @Test func coversEveryWeightInTheLexicon() throws {
        for term in try BookFixture.lexicon().terms {
            for form in term.chemicalForms {
                let entry = try #require(book.entries.first { $0.id == "chemical/\(term.canonical)/\(form.name)" })
                #expect(entry.molarMass?.baseValue == form.molecularWeight.gramsPerMole)
                #expect(entry.facts.contains { $0.source.name == form.source })
            }
        }
    }

    // MARK: Files that are refused

    @Test func refusesABadFile() throws {
        #expect(throws: ReferenceError.unsupportedSchema(2)) {
            try BookFixture.book(changing: "\"schemaVersion\": 1", to: "\"schemaVersion\": 2")
        }
        #expect(throws: ReferenceError.self) { try BookFixture.book(changing: "\"name\": \"PubChem\"", to: "\"name\": \" \"") }
        #expect(throws: ReferenceError.missingSource("nowhere")) {
            try BookFixture.book(changing: "\"source\": \"nist-sp330-2\"", to: "\"source\": \"nowhere\"")
        }
        #expect(throws: ReferenceError.missingSource("NaCl")) { try BookFixture.book(changing: "\"CID 5234\"", to: "\"\"") }
        // The formula people write has to have the atoms the source prints.
        #expect(throws: ReferenceError.badFormula("NaCl2")) {
            try BookFixture.book(changing: "\"formula\": \"NaCl\"", to: "\"formula\": \"NaCl2\"")
        }
        #expect(throws: ReferenceError.badNumber("chlorine: 35,45")) { try BookFixture.book(changing: "\"35.45\"", to: "\"35,45\"") }
        #expect(throws: ReferenceError.unknownForm("glycerol, solid")) {
            try BookFixture.book(changing: "\"form\": \"glycerol\"", to: "\"form\": \"solid\"")
        }
    }

    @Test func aSourceCannotBeBlank() { #expect(throws: ReferenceError.self) { try ReferenceSource(name: "  ") } }
    @Test func anEntryNeedsAFact() {
        #expect(throws: ReferenceError.noFacts("x")) { try ReferenceEntry(id: "x", kind: .term, name: "x", facts: []) }
    }
}

@Suite struct ReferenceAnswerTests {
    let book: Reference

    init() throws { book = try BookFixture.book() }

    private func found(_ subject: String) -> ReferenceEntry? {
        if case .found(let entry)? = book.answer(about: subject) { entry } else { nil }
    }
    private func choices(_ subject: String) -> (ReferenceAnswer.Reason, [String])? {
        if case .choose(let reason, let entries)? = book.answer(about: subject) { (reason, entries.map(\.name)) } else { nil }
    }

    @Test(arguments: ["table salt", "Table Salt?", "the salt", "sodium chloride", "NaCl", "nacl"])
    func saltByAnyName(subject: String) {
        #expect(found(subject)?.formula?.plain == "NaCl")
        #expect(found(subject)?.facts.first?.source.name == "PubChem CID 5234")
    }

    @Test(arguments: ["calcium chloride", "CaCl2"]) func hydratesAreAsked(subject: String) throws {
        let answer = try #require(choices(subject))
        #expect(answer.0 == .severalFit)
        #expect(answer.1 == ["calcium chloride, anhydrous", "calcium chloride, dihydrate", "calcium chloride, hexahydrate"])
    }

    @Test func aHydrateWrittenOutIsClear() {
        #expect(found("CaCl2.2H2O")?.name == "calcium chloride, dihydrate")
        #expect(found("calcium chloride dihydrate")?.name == "calcium chloride, dihydrate")
        #expect(choices("magnesium sulfate")?.1.count == 2)
        #expect(choices("Tris")?.1 == ["Tris base", "Tris hydrochloride"])
    }

    @Test func elementsAndConstants() {
        #expect(found("cobalt")?.id == "element/Co")
        #expect(found("Co")?.id == "element/Co")
        #expect(found("aluminum")?.name == "aluminium")
        #expect(found("Avogadro's number")?.name == "Avogadro constant")
        #expect(found("OD600")?.facts.first?.kind == .definition)
        #expect(found("nano")?.kind == .prefix)
    }

    @Test func anUnlistedFormulaIsAddedUp() throws {
        let entry = try #require(found("Mg3(PO4)2"))
        #expect(entry.kind == .formula)
        #expect(entry.molarMass?.baseValue == 262.86)
        #expect(entry.facts[0].source.name.contains("IUPAC"))
    }

    /// Glucose is not the only C6H12O6, so the formula alone must not be called glucose.
    @Test func anOrganicFormulaNamesNothing() { #expect(found("C6H12O6")?.kind == .formula) }

    /// PBS is read as phosphorus, boron and sulfur only if the person says it is a formula.
    @Test func aShortNameIsNotStatedAsAFormula() {
        #expect(choices("PBS")?.0 == .mayBeShortName)
        #expect(choices("CO")?.0 == .mayBeShortName)
        #expect(found("KOH")?.name == "potassium hydroxide")
    }

    @Test func spellingIsOnlyEverAsked() {
        #expect(choices("sodum chloride")?.0 == .spelling)
        #expect(choices("sodum chloride")?.1 == ["sodium chloride"])
        #expect(choices("glycerl")?.1 == ["glycerol"])
        // A different number is a different thing.
        #expect(book.answer(about: "OD700") == nil)
    }

    @Test(arguments: ["", "  ", "purple", "how are you", "nacl2", "x", "NaCl)", "co"])
    func nothingWhenItDoesNotKnow(subject: String) { #expect(book.answer(about: subject) == nil) }

    @Test func searchPutsTheClosestFirst() {
        #expect(book.search("sod").first?.name == "sodium chloride" || book.search("sod").first?.name.hasPrefix("sod") == true)
        #expect(book.search("chl").contains { $0.name == "sodium chloride" })
        #expect(book.search("cobalt").first?.id == "element/Co")
        #expect(book.search("").isEmpty)
        #expect(book.search("a", limit: 5).count == 5)
    }

    @Test func searchIsQuick() {
        let clock = ContinuousClock()
        let time = clock.measure { for _ in 0..<100 { _ = book.search("chlor"); _ = book.answer(about: "sodum chloride") } }
        #expect(time < .seconds(3))
    }
}

@Suite struct ReferenceLookupTests {
    let book: Reference

    init() throws { book = try BookFixture.book() }

    @Test func thePageFollowsTheWords() {
        #expect(ReferenceLookup(" ", in: book) == .blank)
        if case .matches(let entries) = ReferenceLookup("calc", in: book) { #expect(entries.count >= 4) } else { Issue.record("no matches") }
        if case .answer(let entry) = ReferenceLookup("urea", in: book) { #expect(entry.name == "urea") } else { Issue.record("no answer") }
        #expect(ReferenceLookup("NaCl)", in: book) == .cannotRead(.unmatchedBracket))
        #expect(ReferenceLookup("k2so4", in: book) == .cannotRead(.needsCapitals))
        #expect(ReferenceLookup("Tc2O7", in: book) == .cannotRead(.noStandardWeight("technetium")))
        #expect(ReferenceLookup("purple", in: book) == .nothing)
    }
}
