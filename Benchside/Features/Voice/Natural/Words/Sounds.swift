import Foundation

/// Small steps on phoneme strings, in the alphabet of the Kokoro voices.
///
/// The stress steps and the endings follow the rules of misaki, the program that prepared the text
/// these voices learned from. See THIRD_PARTY_NOTICES.md.
enum Sounds {
    static let strong: Unicode.Scalar = "ˈ"
    static let weak: Unicode.Scalar = "ˌ"
    static let vowels = Set("AIOQWYaeiouæɑɒɐɔəɛɜɪʊʌᵊᵻ".unicodeScalars)
    static let consonants = Set("bdfhjklmnpstvwzðŋɡɹɾʃʒʤʧθʔ".unicodeScalars)
    /// The marks that shape the melody of a sentence.
    static let marks = Set(";:,.!?—…\"()“”".unicodeScalars)

    static func hasVowel(_ sounds: String) -> Bool { sounds.unicodeScalars.contains(where: vowels.contains) }
    static func hasStress(_ sounds: String) -> Bool { sounds.unicodeScalars.contains { $0 == strong || $0 == weak } }

    static func unstressed(_ sounds: String) -> String {
        String(String.UnicodeScalarView(sounds.unicodeScalars.filter { $0 != strong && $0 != weak }))
    }

    /// The loudest syllable becomes a weaker one, as in the first half of "well-mixed".
    static func softened(_ sounds: String) -> String {
        guard sounds.unicodeScalars.contains(strong) else { return sounds }
        let onlyStrong = sounds.unicodeScalars.filter { $0 != weak }.map { $0 == strong ? weak : $0 }
        return String(String.UnicodeScalarView(onlyStrong))
    }

    /// A word with no stress gets some on its first vowel. One with only weak stress keeps it,
    /// unless it has to be `loud`.
    static func stressed(_ sounds: String, loud: Bool) -> String {
        var scalars = Array(sounds.unicodeScalars)
        if scalars.contains(strong) { return sounds }
        if let place = scalars.lastIndex(of: weak) {
            if loud { scalars[place] = strong }
        } else if let place = scalars.firstIndex(where: vowels.contains) {
            scalars.insert(loud ? strong : weak, at: place)
        }
        return String(String.UnicodeScalarView(scalars))
    }

    // MARK: Endings

    static func plural(_ stem: String, _ accent: SpokenAccent) -> String {
        guard let last = stem.unicodeScalars.last else { return stem }
        if "ptkfθ".unicodeScalars.contains(last) { return stem + "s" }
        if "szʃʒʧʤ".unicodeScalars.contains(last) { return stem + (accent == .british ? "ɪz" : "ᵻz") }
        return stem + "z"
    }

    static func past(_ stem: String, _ accent: SpokenAccent) -> String {
        guard let last = stem.unicodeScalars.last else { return stem }
        if "pkfθʃsʧ".unicodeScalars.contains(last) { return stem + "t" }
        if last == "d" { return stem + (accent == .british ? "ɪd" : "ᵻd") }
        if last == "t" { return flapped(stem, accent) + (accent == .british ? "ɪd" : "ᵻd") }
        return stem + "d"
    }

    /// `endsInR` is about the spelling. The British say the r of "measure" only before a vowel.
    static func ongoing(_ stem: String, _ accent: SpokenAccent, endsInR: Bool) -> String {
        if accent == .british, endsInR, let last = stem.unicodeScalars.last, "əː".unicodeScalars.contains(last) {
            return stem + "ɹɪŋ"
        }
        return flapped(stem, accent) + "ɪŋ"
    }

    /// The American t between vowels: "plate", "plated".
    private static func flapped(_ stem: String, _ accent: SpokenAccent) -> String {
        let end = Array(stem.unicodeScalars.suffix(2))
        guard accent == .american, end.count == 2, end[1] == "t", vowels.contains(end[0]) || end[0] == "ɹ" else { return stem }
        return String(stem.dropLast()) + "ɾ"
    }

    // MARK: Letters

    /// Letter names run together, with the weight on the last: "P C R".
    static func spelled(_ letters: [String]) -> String {
        guard let last = letters.last else { return "" }
        return letters.dropLast().map(softened).joined() + last
    }
}
