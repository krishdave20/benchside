import Foundation

/// Text from `Localizable.xcstrings`. All words the app shows or says live in that file, so
/// one test can check them against `docs/COPY.md`.
enum Copy {
    static func text(_ key: String, _ arguments: String...) -> String {
        let format = lookup(key) ?? key
        // Only strings are ever passed in, so a value can never be read as the wrong type.
        return String(format: format, arguments: arguments)
    }

    /// Nil if the file has no such entry.
    static func lookup(_ key: String) -> String? {
        let missing = "\u{0}"
        let found = Bundle.main.localizedString(forKey: key, value: missing, table: nil)
        return found == missing ? nil : found
    }
}
