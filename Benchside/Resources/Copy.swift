import Foundation

/// Text from the string files. All words the app shows or says live in them, so one test can
/// check them against `docs/COPY.md`. Most features have a file of their own.
enum Copy {
    static func text(_ key: String, _ arguments: String...) -> String {
        let format = lookup(key) ?? key
        // Only strings are ever passed in, so a value can never be read as the wrong type.
        return String(format: format, arguments: arguments)
    }

    /// Nil if the files have no such entry.
    static func lookup(_ key: String) -> String? {
        let missing = "\u{0}"
        for table in ["Localizable", "Timers", "Calculators", "Stocks", "Sessions", "Protocols"] {
            let found = Bundle.main.localizedString(forKey: key, value: missing, table: table)
            if found != missing { return found }
        }
        return nil
    }
}
