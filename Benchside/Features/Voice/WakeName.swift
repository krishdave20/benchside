import Foundation

/// Finds "Hey Erlen" in what the recognizer heard, and returns what came after it.
enum WakeName {
    /// Handed to the recognizer, since the name is not in its dictionary.
    static let phrases = ["Hey Erlen", "Erlen"]

    private static let greetings: Set<String> = ["hey", "hay", "hi", "ok", "okay"]
    /// The name is not in a dictionary, so it comes back as whatever sounds closest. Common
    /// first names such as Aaron and Ellen stay out, because someone in the lab may have them.
    private static let names: Set<String> = [
        "erlen", "erlin", "erlan", "erlyn", "ehrlen", "urlen", "earlin", "airlen", "arlen", "arlin", "erlenmeyer",
        "erland", "erwin", "irwin", "ireland",
    ]

    /// Nil if nobody called. Empty if the name was all that was said. `wasHeard` means the name
    /// spotter heard the name, so a greeting with an odd word after it, such as "hey girl", counts.
    static func command(in heard: String, wasHeard: Bool = false) -> String? {
        let words = heard.split { $0.isWhitespace || $0 == "-" }
        let plain = words.map { $0.lowercased().filter(\.isLetter) }
        // The last call counts, because people start again when they trip over a number.
        for start in plain.indices.reversed() where greetings.contains(plain[start]) {
            for length in 1...2 where start + length < plain.count {
                guard names.contains(plain[(start + 1)...(start + length)].joined()) else { continue }
                return words[(start + length + 1)...].joined(separator: " ")
            }
        }
        // "Okay so" is too common to count here.
        guard wasHeard, let start = plain.lastIndex(where: { ["hey", "hay", "hi"].contains($0) }), start + 1 < plain.count
        else { return nil }
        // "Hey Erlen how" can come back as "hey girl and how".
        let isSplit = start + 2 < plain.count && ["and", "in", "on", "an"].contains(plain[start + 2])
        return words[(start + (isSplit ? 3 : 2))...].joined(separator: " ")
    }
}
