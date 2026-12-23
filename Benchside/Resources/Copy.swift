import Foundation

/// Text from the string files. All words the app shows or says live in them, so one test can
/// check them against `docs/COPY.md`. Most features have a file of their own.
enum Copy {
    static func text(_ key: String, _ arguments: String...) -> String { filled(key, arguments) }

    private static func filled(_ key: String, _ arguments: [String]) -> String {
        let format = (Jokes.shared.isOn ? nil : plain(key)) ?? lookup(key) ?? key
        // Only the app's own words are turned down, never a name or note that someone typed.
        let words = Jokes.shared.isLoud ? format : Calm.down(format)
        // Only strings are ever passed in, so a value can never be read as the wrong type.
        return String(format: words, arguments: arguments)
    }

    /// Every way to say this, the usual one first. The others are called `key.way.2`, `key.way.3` and so on.
    static func ways(_ key: String, _ arguments: String...) -> [String] {
        var ways = [filled(key, arguments)]
        while lookup("\(key).way.\(ways.count + 1)") != nil { ways.append(filled("\(key).way.\(ways.count + 1)", arguments)) }
        return ways
    }

    /// The files with the app's words. A new file has to join this list, or its words are not found.
    static let tables = [
        "Localizable", "Timers", "Calculators", "Stocks", "Sessions", "Settings", "Notebook", "Protocols", "Locations", "Account",
        "MyWeek", "Reference", "Planning", "Calendars", "Steps", "Backup", "Bench", "Tools", "Fun", "Paste", "Materials",
    ]

    /// Nil if the files have no such entry.
    static func lookup(_ key: String) -> String? {
        for table in tables {
            if let found = find(key, in: table) { return found }
        }
        return nil
    }

    /// The same line without the joke. It has the same name, in a file of its own.
    static func plain(_ key: String) -> String? { find(key, in: "Plain") }

    private static func find(_ key: String, in table: String) -> String? {
        let missing = "\u{0}"
        let found = Bundle.main.localizedString(forKey: key, value: missing, table: table)
        return found == missing ? nil : found
    }
}
