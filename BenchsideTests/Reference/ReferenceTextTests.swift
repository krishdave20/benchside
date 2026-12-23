import Foundation
import Testing

@testable import Benchside

@Suite struct ReferenceTextTests {
    let book: Reference
    let text = ReferenceText(quantities: QuantityText(locale: Locale(identifier: "en_US")))

    init() throws { book = try BookFixture.book() }

    private func entry(_ subject: String) throws -> ReferenceEntry {
        guard case .found(let entry)? = book.answer(about: subject) else { throw ReferenceError.noFacts(subject) }
        return entry
    }

    @Test func formulasAreDrawnAndSaid() throws {
        let value = try #require(entry("CaCl2·2H2O").facts.first?.value)
        #expect(text.screen(value) == "CaCl₂·2H₂O")
        #expect(text.spoken(value) == "C A C L 2, with 2 H 2 O")
        #expect(text.spokenName(try entry("Mg3(PO4)2")) == "M G 3 open bracket P O 4 close bracket 2")
    }

    @Test func aCopyNamesItsSourceOnce() throws {
        let copy = text.copy(try entry("water")).replacingOccurrences(of: "\u{00A0}", with: " ")
        #expect(copy == "water\nFormula: H₂O\nMolar mass: 18.015 g/mol\nSource: PubChem CID 962")
    }

    @Test func theWorkingIsShown() throws {
        let sum = try book.mass(of: "MgCl2")
        #expect(sum.parts.map { text.working($0) } == ["1 × Mg, 24.305 each", "2 × Cl, 35.45 each"])
        #expect(text.working(sum.parts[1], spoken: true) == "2 of chlorine, 35.45 each")
        #expect(text.varying(sum)?.contains("chlorine") == true)
        #expect(text.varying(try book.mass(of: "NaF")) == nil)
    }

    @Test func everyKindOfFactHasALabel() {
        for kind in ReferenceFact.Kind.allCases { #expect(Copy.lookup("reference.fact.\(kind.rawValue)") != nil, "\(kind)") }
    }

    @Test(arguments: [
        ChemicalFormula.Problem.empty, .tooLong, .unmatchedBracket, .misplacedNumber, .charge, .needsCapitals,
        .unknownSymbol("Xy"), .unexpected("?"), .noStandardWeight("radium"),
    ])
    func everyProblemHasWords(problem: ChemicalFormula.Problem) {
        #expect(!text.problem(problem).hasPrefix("reference."))
    }

    @Test func everythingInTheBookIsInOneChapter() {
        let chapters = Reference.chapters.map(book.chapter)
        #expect(chapters.allSatisfy { !$0.isEmpty })
        #expect(chapters.flatMap { $0.map(\.id) }.sorted() == book.entries.map(\.id).sorted())
        #expect(book.chapter(.element).count == 118 && book.chapter(.element).first?.name.lowercased() == "hydrogen")
        for kind in Reference.chapters { #expect(Copy.lookup("reference.chapter.\(kind.rawValue)") != nil) }
    }
}
