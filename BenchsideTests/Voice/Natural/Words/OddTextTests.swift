import Foundation
import Testing

@testable import Benchside

/// People type anything. Nothing may crash, go missing or reach the model as an unknown symbol.
@Suite struct OddTextTests {
    @Test(arguments: [
        "日本語", "Привет", "مرحبا", "🔬🧪", "👩🏽‍🔬 did it", "café naïve Ångström Straße", "ᚠᚢᚦ", "x̶y̶", "½ cup", "10₂", "ⅷ",
        "٣ tubes",
        "a\u{0}b", "\u{200B}hidden\u{FEFF}", "tab\tand\rreturn", "''''", "it''s", "'quoted'", "-", "--", "- item", "5 -",
        "5-", "-5-", "5:", ":5",
        "1:2:3:4", "1/2/3", "//", "http://example.com/a?b=c", "a@b.c", "#!$%^&*", "<b>x</b>", "{{x}}", "%@ %1$@ %%",
        "C:\\x", "1.", "1..2", ".",
        "...", "?!?!", "''", "\"", "\"\"\"", "(", ")(", "10^", "10^-", "e5", "1e", "1e-", "2x", "x2", "× g", "µ", "°", "µµ",
        "5 °", "'s", "s'", "I", "a",
        "A.B.C.D.", "WT_rep_02__final", "---5", "+-5", "5+-", "1,", ",1", "1,,2", "1,23,4", "00:00", "25:99", "9:30:99",
        "1:", "$", "$5", "$1.50",
        "٠١٢", "12345678901234567890.123456789", "ATGCATGCATGCATGCATGCATGC", "A T G C A T G C A T G C", "İstanbul", "ŋ",
        "ß", "ǅ", "ﬁlter",
    ])
    func oddTextIsSaid(text: String) throws {
        let tokens = try Spoken.tokens()
        for accent in SpokenAccent.allCases {
            let problem = try Spoken.problem(with: text, Spoken.words(accent), tokens)
            #expect(problem == nil)
        }
    }

    @Test(arguments: ["", " ", "\n\n", "\u{200B}"]) func nothingStaysNothing(text: String) throws {
        #expect(try Spoken.words(.american).line(for: text) == .init(phonemes: "", guesses: []))
    }

    @Test func aStrangeSymbolIsNamedAndReported() throws {
        let line = try Spoken.words(.american).line(for: "🔬")
        #expect(line.phonemes == "mˈIkɹəskˌOp")
        #expect(line.guesses == [.init(word: "🔬", way: .letters)])
    }

    /// The same random texts every time, from pieces that are likely to confuse a reader.
    @Test func randomTextIsSaid() throws {
        var state: UInt64 = 42
        func random(_ limit: Int) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int(state >> 33) % limit
        }
        let parts = [
            "5", "10", "0", "1,500", "0.5", "a", "A", "x", "×", "g", "µ", "L", "°", "C", "-", "–", "/", ":", ".", ",", "'",
            "\"", "(", ")", "^",
            "e", "%", " ", " ", " ", "\n", "mL", "min", "pH", "kan", "the", "Zq", "⁸", "²", "+", "_", "E.", "am", "PM", "w",
            "v", "$", "st", "é", "語", "🧪",
        ]
        let tokens = try Spoken.tokens()
        let words = try SpokenAccent.allCases.map(Spoken.words)
        for _ in 0..<3000 {
            let text = (0..<1 + random(12)).map { _ in parts[random(parts.count)] }.joined()
            #expect(Spoken.problem(with: text, words[random(2)], tokens) == nil)
        }
    }

    @Test func aVeryLongTextIsCutToFit() throws {
        let words = try Spoken.words(.american)
        let tokens = try Spoken.tokens()
        for text in [
            String(repeating: "vortex the tube and ", count: 300), String(repeating: "x", count: 5000), String(repeating: "Zq9", count: 1000),
            String(repeating: "7", count: 2000), String(repeating: "wash, spin, ", count: 200),
        ] {
            #expect(Spoken.problem(with: text, words, tokens) == nil)
        }
    }
}
