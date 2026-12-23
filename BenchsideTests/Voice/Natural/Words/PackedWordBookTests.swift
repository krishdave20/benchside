import Foundation
import Testing

@testable import Benchside

@Suite struct PackedWordBookTests {
    private func file(_ accent: SpokenAccent) throws -> URL {
        let name = accent == .british ? "WordBook-British" : "WordBook-American"
        return try #require(Bundle.main.url(forResource: name, withExtension: "words"))
    }

    @Test func findsWordsFromEveryPartOfTheFile() throws {
        let book = try PackedWordBook(url: file(.american))
        #expect(book.count == 90_190)
        #expect(book.sounds(of: "kanamycin") == WordSounds(usual: "kˌænəmˈIsɪn"))
        #expect(book.sounds(of: "record") == WordSounds(usual: "ɹˈɛkəɹd", others: [.verb: "ɹəkˈɔɹd"]))
        // The first and the last word.
        #expect(book.sounds(of: "'Merica") != nil)
        #expect(book.sounds(of: "zymurgy") != nil)
        #expect(try PackedWordBook(url: file(.british)).sounds(of: "water") == WordSounds(usual: "wˈɔːtə"))
    }

    @Test(arguments: ["", "zzzzzz", "!", "kanamycinn", "Kanamycin", "\u{10FFFF}", String(repeating: "a", count: 5000)])
    func unknownWordsAreNil(word: String) throws {
        #expect(try PackedWordBook(url: file(.american)).sounds(of: word) == nil)
    }

    /// These carry the mark of a source that the app must not use. They have entries of our own.
    @Test func leavesOutTheSuspectWords() throws {
        let book = try PackedWordBook(url: file(.american))
        for word in ["deduce", "deduct", "deduction", "deductible", "deductive", "dedans"] { #expect(book.sounds(of: word) == nil) }
    }

    @Test func aDamagedFileIsAnErrorAndNeverACrash() throws {
        #expect(throws: WordBookError.damaged) { try PackedWordBook(data: Data()) }
        #expect(throws: WordBookError.damaged) { try PackedWordBook(data: Data("not a word book".utf8)) }
        let whole = try Data(contentsOf: file(.american))
        for size in [14, 200, 5000, 40_000, whole.count / 2] {
            guard let book = try? PackedWordBook(data: whole.prefix(size)) else { continue }
            for word in ["apple", "kanamycin", "zymurgy"] { _ = book.sounds(of: word) }
        }
        var broken = whole
        for place in stride(from: 40, to: broken.count, by: 97) { broken[place] = 255 }
        if let book = try? PackedWordBook(data: broken) {
            for word in ["apple", "kanamycin", "zymurgy"] { _ = book.sounds(of: word) }
        }
    }

    /// Prints the numbers. The limits are loose, because a busy machine must not fail the test.
    @Test func opensFast() throws {
        let clock = ContinuousClock()
        let before = Memory.now()
        var words: SpokenWords?
        let open = try clock.measure { words = try SpokenWords(accent: .american) }
        let loaded = try #require(words)
        let first = clock.measure { _ = loaded.line(for: "Add 250 microliters of kanamycin.") }
        let many = clock.measure { for _ in 0..<100 { _ = loaded.line(for: "Add 250 microliters of kanamycin.") } }
        print("Word book: opened in \(open), first line in \(first), then \(many / 100) a line, \(Memory.now() - before) MB more")
        #expect(open < .seconds(1))
        #expect(many / 100 < .milliseconds(100))
    }
}
