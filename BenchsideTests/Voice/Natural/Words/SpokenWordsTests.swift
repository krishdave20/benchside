import Foundation
import Testing

@testable import Benchside

@Suite struct SpokenWordsTests {
    @Test(arguments: [
        ("Timer set for five minutes!", "tˈIməɹ sˈɛt fɔɹ fˈIv mˈɪnəts!"),
        ("Add 250 microliters of kanamycin.", "ˈæd tˈu hˈʌndɹəd fˈɪfti mˈIkɹəlˌiɾəɹz ʌv kˌænəmˈIsɪn."),
        ("Digest with DpnI.", "dIʤˈɛst wɪð dˌipˌiˈɛn wˈʌn."),
        ("HEK293 cells", "hˈɛk tˈu nˈIndi θɹˈi sˈɛlz"),
        ("PCR", "pˌisˌiˈɑɹ"),
        ("the Taq", "ðə tˈæk"),
        ("Did you label that tube?", "dˈɪd ju lˈAbəl ðæt tˈub?"),
        ("“Yes,” he said.", "“jˈɛs,” hi sˈɛd."),
        ("well-mixed", "wˌɛlmˈɪkst"),
    ])
    func readsAmerican(text: String, phonemes: String) throws {
        #expect(try Spoken.words(.american).line(for: text) == .init(phonemes: phonemes, guesses: []))
    }

    @Test(arguments: [
        ("250 microliters", "tˈuː hˈʌndɹəd and fˈɪfti mˈIkɹQlˌiːtəz"),
        ("the Taq", "ðə tˈak"),
        ("measuring", "mˈɛʒəɹɪŋ"),
        ("HEK293", "hˈɛk tˈuː nˈInti θɹˈiː"),
    ])
    func readsBritish(text: String, phonemes: String) throws {
        #expect(try Spoken.words(.british).line(for: text) == .init(phonemes: phonemes, guesses: []))
    }

    // MARK: Words that change

    @Test func smallWordsFitTheSoundThatFollows() throws {
        let words = try Spoken.words(.american)
        #expect(words.line(for: "the apple, the pear").phonemes == "ði ˈæpᵊl, ðə pˈɛɹ")
        #expect(words.line(for: "to eat, to drink").phonemes == "tʊ ˈit, tə dɹˈɪŋk")
        // "the MgCl2": the letter M starts with a vowel.
        #expect(words.line(for: "the MgCl2").phonemes.hasPrefix("ði "))
    }

    @Test(arguments: [
        ("The record", "ɹˈɛkəɹd"), ("Record the volume", "ɹəkˈɔɹd"), ("to record", "ɹəkˈɔɹd"),
        ("Read the step", "ɹˈid"), ("I have read it", "ɹˈɛd"), ("Have you read it?", "ɹˈɛd"),
        ("What did you use?", "jˈuz"), ("the use of it", "jˈus"),
        ("the restriction digest", "dˈIʤˌɛst"), ("Digest the plasmid", "dIʤˈɛst"), ("Digest 1 µg", "dIʤˈɛst"),
        ("Close the lid", "klˈOz"), ("close to done", "klˈOs"),
    ])
    func oneSpellingWithTwoSounds(text: String, sounds: String) throws {
        let spoken = try Spoken.words(.american).line(for: text).phonemes.split(separator: " ").map(String.init)
        #expect(spoken.contains { $0.trimmingCharacters(in: .punctuationCharacters) == sounds }, "\(spoken)")
    }

    @Test(arguments: [
        ("aliquots", "ˈæləkwˌɑts"), ("aliquoted", "ˈæləkwˌɑɾᵻd"), ("washes", "wˈɔʃᵻz"), ("vortexed", "vˈɔɹtˌɛkst"),
        ("spinning", "spˈɪnɪŋ"), ("colonies", "kˈɑləniz"), ("minipreps", "mˈɪnipɹˌɛps"), ("plating", "plˈAɾɪŋ"),
    ])
    func addsEndings(word: String, phonemes: String) throws {
        #expect(try Spoken.words(.american).line(for: word) == .init(phonemes: phonemes, guesses: []))
    }

    // MARK: Guesses

    @Test func reportsWhatItGuessedInOrder() throws {
        let line = try Spoken.words(.american).line(for: "Mix glorbizyme with XQT from the freezerbox, then kanamycin.")
        #expect(line.guesses == [
            .init(word: "glorbizyme", way: .spelling), .init(word: "XQT", way: .letters), .init(word: "freezerbox", way: .parts),
        ])
    }

    @Test(arguments: ["glorbizyme", "zorbinol", "phosphotase", "strnad", "Xochitl", "bleomycin's", "rhythmb", "aeiou", "yyyy", "eee"])
    func aNewWordGetsSoundsInBothAccents(word: String) throws {
        for accent in SpokenAccent.allCases {
            let line = try Spoken.words(accent).line(for: word)
            #expect(Sounds.hasVowel(line.phonemes), "\(line)")
            #expect(Sounds.hasStress(line.phonemes), "\(line)")
        }
    }

    @Test func theEndingOfANewWordCarriesTheStress() {
        let american = LetterSounds(accent: .american)
        #expect(american.sounds(of: "zorbamycin").hasSuffix("mˈIsɪn"))
        #expect(american.sounds(of: "blorbase").hasSuffix("ˌAs"))
        #expect(LetterSounds(accent: .british).sounds(of: "tolar") == "tˈɒlɑː")
    }

    // MARK: The files

    @Test func everyHandWrittenWordIsReadable() throws {
        let tokens = try Spoken.tokens()
        for accent in SpokenAccent.allCases {
            let words = try Spoken.words(accent)
            #expect(words.hand.words.count > 200)
            for word in words.hand.words {
                let line = words.line(for: word)
                #expect(line.guesses.isEmpty, "\(word): \(line.guesses)")
                #expect(Spoken.problem(with: word, words, tokens) == nil)
            }
        }
    }

    @Test func aVoiceNameTellsTheAccent() {
        #expect(SpokenAccent(voice: "af_heart") == .american)
        #expect(SpokenAccent(voice: "bm_george") == .british)
    }

    @Test func aMissingFileIsAnError() {
        #expect(throws: WordBookError.missingFile("WordBook-American")) {
            try SpokenWords(accent: .american, bundle: Bundle(for: JSONDecoder.self))
        }
    }

    /// Another dictionary can take the place of the packed one.
    @Test func worksWithAnyWordBook() {
        struct TwoWords: WordBook {
            func sounds(of word: String) -> WordSounds? {
                ["hello": "həlˈO", "world": "wˈɜɹld"][word].map { WordSounds(usual: $0) }
            }
        }
        let words = SpokenWords(accent: .american, book: TwoWords(), hand: HandWords(text: "", accent: .american))
        #expect(words.line(for: "hello worlds.").phonemes == "həlˈO wˈɜɹldz.")
        #expect(!words.line(for: "XY 12 qwrt").phonemes.isEmpty)
    }
}
