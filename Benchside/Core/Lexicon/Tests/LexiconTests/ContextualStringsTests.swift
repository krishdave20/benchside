import Testing

@testable import Lexicon

@Suite struct ContextualStringsTests {
    let lexicon: LabLexicon

    init() throws {
        lexicon = try LabLexicon.bundled()
    }

    static let selections: [Set<Toolkit>] = [
        [], [.core], [.core, .molecular], [.core, .microbialCulture], [.core, .cellCulture],
        [.synthesis], Set(Toolkit.allCases),
    ]

    @Test(arguments: selections)
    func staysWithinApplesLimit(toolkits: Set<Toolkit>) {
        let phrases = lexicon.contextualStrings(for: toolkits)
        #expect(LabLexicon.recognizerPhraseLimit == 100)
        #expect(!phrases.isEmpty && phrases.count <= 100)
        #expect(Set(phrases.map { $0.lowercased() }).count == phrases.count)
    }

    @Test func activeToolkitsComeFirst() throws {
        let active: Set<Toolkit> = [.cellCulture]
        let phrases = lexicon.contextualStrings(for: active)
        let isActive = try phrases.map { phrase in
            let owner = try #require(lexicon.terms.first { $0.biasPhrases.contains(phrase) })
            return !owner.toolkits.isDisjoint(with: active)
        }
        // Once an inactive phrase appears, no active one may follow it.
        let firstInactive = isActive.firstIndex(of: false) ?? isActive.count
        #expect(firstInactive > 0)
        #expect(!isActive[firstInactive...].contains(true))
    }

    @Test func changingToolkitsChangesTheSelection() {
        let cells = lexicon.contextualStrings(for: [.core, .cellCulture], limit: 60)
        let microbes = lexicon.contextualStrings(for: [.core, .microbialCulture], limit: 60)
        #expect(cells.contains("trypan blue") && !microbes.contains("trypan blue"))
        #expect(microbes.contains("kan") && !cells.contains("kan"))
    }

    @Test func priorityDecidesWhatIsCut() throws {
        let terms = [
            Term(canonical: "low", category: .reagent, toolkits: [.core], biasPhrases: ["low"], priority: .low),
            Term(canonical: "high", category: .reagent, toolkits: [.core], biasPhrases: ["high", "tall"], priority: .high),
            Term(canonical: "other", category: .reagent, toolkits: [.molecular], biasPhrases: ["other"], priority: .high),
        ]
        let small = try LabLexicon(version: "1.0.0", terms: terms)
        #expect(small.contextualStrings(for: [.core]) == ["high", "tall", "low", "other"])
        #expect(small.contextualStrings(for: [.core], limit: 2) == ["high", "tall"])
        #expect(small.contextualStrings(for: [.core], limit: 0).isEmpty)
        #expect(small.contextualStrings(for: [.core], limit: -1).isEmpty)
    }

    @Test func limitCannotExceedApples() throws {
        let terms = (0..<150).map {
            Term(canonical: "term\($0)", category: .reagent, toolkits: [.core], biasPhrases: ["term\($0)"])
        }
        let big = try LabLexicon(version: "1.0.0", terms: terms)
        #expect(big.contextualStrings(for: [.core], limit: 500).count == 100)
    }

    @Test func benchPhrasesLeaveRoomForTheTerms() {
        let phrases = lexicon.recognizerPhrases(for: [.core, .microbialCulture])
        #expect(phrases.count == 100 && Set(phrases.map { $0.lowercased() }).count == 100)
        #expect(phrases.contains("supernatant") && phrases.contains("kan"))
        #expect(lexicon.knows(word: "Shock") && lexicon.knows(word: "ampicillin") && !lexicon.knows(word: "shop"))
    }

    /// Apple asks for one or two words per phrase.
    @Test func phrasesAreShort() {
        for phrase in lexicon.terms.flatMap(\.biasPhrases) {
            #expect((1...2).contains(phrase.split(separator: " ").count), "\(phrase)")
        }
    }

    @Test func everyBiasPhraseCanBeLookedUp() {
        for term in lexicon.terms {
            for phrase in term.biasPhrases {
                #expect(lexicon.terms(matching: phrase).contains(term), "\(phrase)")
            }
        }
    }
}
