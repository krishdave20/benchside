import Foundation

/// The two kinds of English the natural voices speak.
enum SpokenAccent: String, Sendable, CaseIterable {
    case american, british

    /// The names of Kokoro's voices start with a letter for the accent: af_heart, bm_george.
    init(voice: String) { self = voice.hasPrefix("b") ? .british : .american }
}

/// What a word is doing in its sentence. "The record" and "to record" sound different.
enum WordRole: Character, Sendable {
    case noun = "n", verb = "v", adjective = "j", adverb = "r"
    /// "She read it", "it was read" and "I have read".
    case past = "d", participle = "p", present = "o"
    /// "That tube", but not "the tube that leaks".
    case pointing = "t"
    /// The last word before a pause, where small words are said in full: "Yes, you can."
    case atPause = "e"
}

/// How one word sounds.
struct WordSounds: Equatable, Sendable {
    let usual: String
    /// Only where it differs. An empty text means: say it letter by letter.
    var others: [WordRole: String] = [:]

    /// For the first role that the dictionary has something for.
    func sounds(as roles: [WordRole]) -> String { roles.lazy.compactMap { others[$0] }.first ?? usual }
}

/// A pronunciation dictionary. The rest of the code knows only this, so that another dictionary
/// can take the place of the one in the app.
protocol WordBook: Sendable {
    /// Matches capitals exactly. Trying other forms of a word is up to the caller.
    func sounds(of word: String) -> WordSounds?
}

enum WordBookError: Error, Equatable {
    case missingFile(String)
    case damaged
}
