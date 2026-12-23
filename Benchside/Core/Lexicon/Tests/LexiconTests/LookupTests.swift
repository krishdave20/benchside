import Foundation
import Testing

@testable import Lexicon

@Suite struct LookupTests {
    let lexicon: LabLexicon

    init() throws {
        lexicon = try LabLexicon.bundled()
    }

    @Test func everySpokenVariantFindsItsTerm() {
        for term in lexicon.terms {
            for spoken in [term.canonical] + term.spokenVariants {
                #expect(
                    lexicon.terms(matching: spoken).contains(term),
                    "\(spoken) does not find \(term.canonical)")
            }
        }
    }

    @Test func caseAndPunctuationDoNotMatter() {
        for term in lexicon.terms {
            for spoken in [term.canonical] + term.spokenVariants {
                let messy = "  \(spoken.uppercased().replacingOccurrences(of: " ", with: "-"))?! "
                #expect(lexicon.terms(matching: messy).contains(term), "\(messy)")
            }
        }
    }

    @Test(arguments: [
        ("amp", "ampicillin"), ("kan", "kanamycin"), ("cam", "chloramphenicol"),
        ("tet", "tetracycline"), ("gent", "gentamicin"), ("spec", "spectinomycin"),
        ("carb", "carbenicillin"),
    ])
    func benchShorthand(spoken: String, canonical: String) {
        #expect(lexicon.terms(matching: spoken).map(\.canonical) == [canonical])
    }

    @Test(arguments: [
        ("Kan", "kanamycin", true), ("kanamycin", "KAN", true), ("Loading dye", "loading-dye", true),
        ("kanamycin", "ampicillin", false), ("kanamycin plasmid prep", "kanamycin", false), ("", "", false),
        ("?", "!", false),
    ])
    func namesForTheSameThing(a: String, b: String, isSame: Bool) {
        #expect(lexicon.isSameName(a, b) == isSame)
    }

    @Test(arguments: [
        ("e coli", "E. coli"), ("ecoli", "E. coli"), ("DH5α", "DH5-alpha"),
        ("dh5 alpha", "DH5-alpha"), ("xgal", "X-gal"), ("β-mercaptoethanol", "beta-mercaptoethanol"),
        ("BME", "beta-mercaptoethanol"), ("mini prep", "miniprep"), ("od 600", "OD600"),
        ("mils", "mL"), ("ul", "µL"), ("\u{03BC}L", "µL"), ("\u{00B5}L", "µL"),
    ])
    func spellingsThatVary(spoken: String, canonical: String) {
        #expect(lexicon.terms(matching: spoken).map(\.canonical) == [canonical])
    }

    @Test func mikesIsAmbiguous() {
        let matches = Set(lexicon.terms(matching: "mikes").map(\.canonical))
        #expect(matches == ["µg", "µL"])
    }

    /// Any variant shared by two terms has to be on this list on purpose. A new entry here
    /// means the parser needs a rule to tell the two apart.
    @Test func onlyKnownVariantsAreAmbiguous() {
        var owners: [String: Set<String>] = [:]
        for term in lexicon.terms {
            for spoken in [term.canonical] + term.spokenVariants {
                owners[normalizedKey(spoken), default: []].insert(term.canonical)
            }
        }
        let shared = Set(owners.filter { $0.value.count > 1 }.keys)
        #expect(shared == ["mike", "mikes", "mic", "mics", "g", "gs"])
    }

    @Test(arguments: ["", "   ", "?!", "banana", "amp amp"])
    func unknownTextFindsNothing(spoken: String) {
        #expect(lexicon.terms(matching: spoken).isEmpty)
    }
}
