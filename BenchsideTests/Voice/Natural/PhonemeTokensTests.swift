import Foundation
import Testing

@testable import Benchside

@Suite struct PhonemeTokensTests {
    private let tokens: PhonemeTokens

    init() throws {
        let json = #"{"version": "1.0", "model": {"vocab": {"$": 0, "a": 43, "ˈ": 156, " ": 16, "\#u{303}": 17}}}"#
        tokens = try PhonemeTokens(tokenizerJSON: Data(json.utf8))
    }

    @Test func addsAZeroAtEachEnd() throws {
        #expect(try tokens.tokens(for: "ˈa a") == [0, 156, 43, 16, 43, 0])
    }

    @Test func readsACombiningMarkApartFromItsLetter() throws {
        #expect(try tokens.tokens(for: "a\u{303}") == [0, 43, 17, 0])
    }

    @Test func refusesASymbolTheModelDoesNotKnow() {
        #expect(throws: NaturalSpeechError.unknownPhoneme("7")) { try tokens.tokens(for: "a7") }
    }

    @Test func refusesNothingAndTooMuch() {
        #expect(throws: NaturalSpeechError.badLength(0)) { try tokens.tokens(for: "") }
        #expect(throws: NaturalSpeechError.badLength(511)) {
            try tokens.tokens(for: String(repeating: "a", count: 511))
        }
        #expect(throws: Never.self) { try tokens.tokens(for: String(repeating: "a", count: 510)) }
    }

    @Test(arguments: [
        ("aaaaa. bbbbb! ccccc?", ["aaaaa.", "bbbbb!", "ccccc?"]),
        ("aaaaa. bbbbb", ["aaaaa.", "bbbbb"]),
        ("a! bbbbb.", ["a! bbbbb."]),
        ("aaaaa. b.", ["aaaaa. b."]),
        ("a.", ["a."]),
        ("aaaaa, bbbbb.", ["aaaaa, bbbbb."]),
        ("", []),
    ])
    func cutsAtSentencesAndJoinsShortOnes(phonemes: String, pieces: [String]) {
        #expect(PhonemeTokens.sentences(in: phonemes, shortest: 5) == pieces)
    }
}

@Suite struct VoiceStylesTests {
    /// Row 0 is all zeros, row 1 all ones, and so on.
    private func file(rows: Int) -> Data {
        let values = (0..<rows).flatMap { [Float](repeating: Float($0), count: VoiceStyles.width) }
        return values.withUnsafeBytes { Data($0) }
    }

    @Test func picksTheRowForTheLength() throws {
        let voice = try VoiceStyles(data: file(rows: 3))
        #expect(voice.rows == 3)
        #expect([1, 2, 3].map { voice.row(phonemeCount: $0)[0] } == [0, 1, 2])
        #expect(voice.row(phonemeCount: 2).count == VoiceStyles.width)
    }

    @Test func lengthsOutsideTheTableUseTheNearestRow() throws {
        let voice = try VoiceStyles(data: file(rows: 3))
        #expect(voice.row(phonemeCount: 0)[0] == 0)
        #expect(voice.row(phonemeCount: 99)[0] == 2)
    }

    @Test func refusesAFileThatIsCutShort() {
        #expect(throws: NaturalSpeechError.badVoiceFile) { try VoiceStyles(data: file(rows: 1).dropLast()) }
        #expect(throws: NaturalSpeechError.badVoiceFile) { try VoiceStyles(data: Data()) }
    }
}

@Suite struct LongSentenceTests {
    @Test func aSentenceTooLongForTheModelIsCutAtACommaOrASpace() {
        let withCommas = String(repeating: "aaaa bbbb, ", count: 100)
        let pieces = PhonemeTokens.sentences(in: withCommas)
        #expect(pieces.count == 3)
        #expect(pieces.allSatisfy { $0.unicodeScalars.count <= PhonemeTokens.limit && $0.hasSuffix(",") })
        #expect(pieces.joined(separator: " ") == withCommas.trimmingCharacters(in: .whitespaces))

        let words = Array(repeating: "aaaa", count: 200).joined(separator: " ")
        #expect(PhonemeTokens.sentences(in: words).joined(separator: " ") == words)

        let oneWord = String(repeating: "a", count: 1200)
        #expect(PhonemeTokens.sentences(in: oneWord).map(\.count) == [510, 510, 180])
    }
}
