import Foundation
import Lexicon
import Testing

@testable import Benchside

/// Every line the app has, in both accents, has to come out as sounds the voice model knows.
@Suite struct SpokenStringsTests {
    /// What the app puts into its lines: numbers, times, names, and things that people type.
    private static let samples = [
        ["12", "3", "8", "1", "40"],
        ["kanamycin", "250 microliters", "9:30\u{202F}AM", "Miniprep", "0.5 percent"],
        ["KD-0142-b", "Zorbex wash", "1.5", "E. coli", "A1"],
    ]

    private static func strings() throws -> [(key: String, format: String)] {
        try (Copy.tables + ["Plain"]).flatMap { table in
            let url = try #require(
                Bundle.main.url(forResource: table, withExtension: "strings", subdirectory: nil, localization: "en"), "\(table)")
            let entries = try #require(NSDictionary(contentsOf: url) as? [String: String], "\(table)")
            return entries.map { (key: "\(table) \($0.key)", format: $0.value) }
        }
    }

    @Test(arguments: SpokenAccent.allCases) func everyStringCanBeSaid(accent: SpokenAccent) throws {
        let words = try Spoken.words(accent)
        let tokens = try Spoken.tokens()
        let strings = try Self.strings()
        #expect(strings.count > 2000)
        var problems: [String] = []
        for string in strings {
            let texts = string.format.contains("%")
                ? Self.samples.map { String(format: string.format, arguments: $0) } : [string.format]
            for text in Set(texts + texts.map(Calm.down)) {
                if let problem = Spoken.problem(with: text, words, tokens) { problems.append("\(string.key): \(problem)") }
            }
        }
        #expect(problems.isEmpty, "\(problems.prefix(20).joined(separator: "\n"))")
    }

    /// The app's own words are all known. A new one that is not belongs in `HandWords.tsv`.
    @Test(arguments: SpokenAccent.allCases) func noWordOfTheAppIsGuessed(accent: SpokenAccent) throws {
        let words = try Spoken.words(accent)
        let allowed = Set(["Scratchpad", "WHEEEEEEE", "Wheeeeeee", "erlenbackup"])
            // Names on the credits page, which is only ever read.
            .union(["MIT", "ONNX", "Kokoro", "hexgrad", "misaki"])
        let guessed = try Self.strings().flatMap { string in
            words.line(for: String(format: string.format, arguments: Self.samples[0])).guesses.map(\.word)
        }
        #expect(Set(guessed).subtracting(allowed).isEmpty)
    }

    @Test(arguments: SpokenAccent.allCases) func noWordOfTheLabIsGuessed(accent: SpokenAccent) throws {
        let words = try Spoken.words(accent)
        let tokens = try Spoken.tokens()
        var guessed: Set<String> = []
        for term in try LabLexicon.bundled().terms {
            for name in [term.canonical] + term.spokenVariants + term.biasPhrases {
                #expect(Spoken.problem(with: name, words, tokens) == nil)
                guessed.formUnion(words.line(for: name).guesses.map(\.word))
            }
        }
        #expect(guessed.subtracting(["gs"]).isEmpty)
    }
}
