import Foundation

@testable import Benchside

/// The word books that ship in the app, opened once for all tests.
enum Spoken {
    static let american = Result { try SpokenWords(accent: .american) }
    static let british = Result { try SpokenWords(accent: .british) }

    static func words(_ accent: SpokenAccent) throws -> SpokenWords { try (accent == .british ? british : american).get() }

    /// Every symbol in the `tokenizer.json` of Kokoro-82M v1.0.
    static let alphabet = "$;:,.!?—…\"()“” \u{303}ʣʥʦʨᵝꭧAIOQSTWYᵊabcdefhijklmnopqrstuvwxyzɑɐɒæβɔɕçɖðʤəɚɛɜɟɡɥɨɪʝɯɰŋɳɲɴøɸθœɹɾɻʁɽʂʃʈʧʊʋʌɣɤχʎʒʔˈˌːʰʲ↓→↗↘ᵻ"

    static func tokens() throws -> PhonemeTokens {
        let vocab = Dictionary(uniqueKeysWithValues: alphabet.unicodeScalars.enumerated().map { (String($1), $0) })
        return try PhonemeTokens(tokenizerJSON: JSONEncoder().encode(["model": ["vocab": vocab]]))
    }

    /// What is wrong with a line, or nil if the model can read all of it.
    static func problem(with text: String, _ words: SpokenWords, _ tokens: PhonemeTokens) -> String? {
        let line = words.line(for: text)
        let hasWords = text.contains { $0.isLetter || $0.isNumber }
        if hasWords, !Sounds.hasVowel(line.phonemes) { return "nothing said: \(text)" }
        if line.phonemes.contains("  ") || line.phonemes.hasPrefix(" ") { return "stray space: \(text) -> \(line.phonemes)" }
        for piece in PhonemeTokens.sentences(in: line.phonemes) {
            do { _ = try tokens.tokens(for: piece) } catch { return "\(error): \(text) -> \(line.phonemes)" }
        }
        return nil
    }
}
