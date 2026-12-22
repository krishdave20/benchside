import Foundation

/// Finds "Hey Benchside" in what the recognizer heard, and returns what came after it.
enum WakeName {
    /// Handed to the recognizer, since the name is not in its dictionary.
    static let phrases = ["Hey Benchside", "Benchside"]

    private static let greetings: Set<String> = ["hey", "hay", "hi", "ok", "okay"]
    /// A made-up name comes back as whatever words sound closest. "At the bench side" is
    /// ordinary lab talk, which is why the greeting has to be there too.
    private static let names: Set<String> = [
        "benchside", "benchsides", "benchsite", "benchsight", "beachside", "bedside",
    ]

    /// Nil if nobody called. Empty if the name was all that was said.
    static func command(in heard: String) -> String? {
        let words = heard.split { $0.isWhitespace || $0 == "-" }
        let plain = words.map { $0.lowercased().filter(\.isLetter) }
        // The last call counts, because people start again when they trip over a number.
        for start in plain.indices.reversed() where greetings.contains(plain[start]) {
            for length in 1...2 where start + length < plain.count {
                guard names.contains(plain[(start + 1)...(start + length)].joined()) else { continue }
                return words[(start + length + 1)...].joined(separator: " ")
            }
        }
        return nil
    }
}
