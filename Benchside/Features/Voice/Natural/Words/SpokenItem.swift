/// One thing to say, after numbers, units and codes have been turned into words.
struct SpokenItem: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case word(String)
        /// Letter by letter: "PCR". `isPlural` is for "PCRs".
        case letters(String, isPlural: Bool)
        case mark(Character)
    }

    var kind: Kind
    /// Runs on from the item before it, like the second half of "well-mixed".
    var isJoined = false
    /// A single letter that belongs with the letter before it: the H of "p H".
    var isSameRun = false
    /// Nothing says that this is right, so it is reported.
    var isGuess = false
}

/// A word that Erlen may have said wrongly, and how it was read.
struct GuessedWord: Hashable, Sendable {
    enum Way: String, Sendable {
        /// From the spelling alone.
        case spelling
        /// Put together from words or parts that are known.
        case parts
        /// Letter by letter, or by the name of a symbol.
        case letters
    }

    let word: String
    let way: Way
}

/// Symbols of units that people type. The names come from the app's own string file, where they
/// are already spelled out for speech.
struct UnitWords: Sendable {
    /// Takes a symbol and whether there is one of it.
    var name: @Sendable (_ symbol: String, _ isOne: Bool) -> String? = { symbol, isOne in
        Copy.lookup("unit.\(symbol).\(isOne ? "one" : "other")")
    }

    private static let sameUnit = [
        "uL": "µL", "ul": "µL", "µl": "µL", "ml": "mL", "l": "L", "nl": "nL", "ug": "µg", "uM": "µM", "umol": "µmol", "hr": "h",
        "hrs": "h", "sec": "s", "secs": "s", "mins": "min", "x": "X", "RPM": "rpm", "Rpm": "rpm", "cfu": "CFU", "xg": "× g",
        "×g": "× g", "cm2": "cm²", "mm2": "mm²",
    ]
    /// Units that the calculators never use, so the app has no name for them.
    private static let others = [
        "kDa": ("kilodalton", "kilodaltons"), "Da": ("dalton", "daltons"), "nm": ("nanometer", "nanometers"),
        "µm": ("micron", "microns"), "um": ("micron", "microns"), "V": ("volt", "volts"), "W": ("watt", "watts"),
        "mA": ("milliamp", "milliamps"), "ms": ("millisecond", "milliseconds"), "CFU": ("C F U", "C F U"),
        "Hz": ("hertz", "hertz"), "°F": ("degree Fahrenheit", "degrees Fahrenheit"), "wk": ("week", "weeks"),
        "w/v": ("weight per volume", "weight per volume"), "v/v": ("volume per volume", "volume per volume"),
        "rcf": ("R C F", "R C F"), "°": ("degree", "degrees"),
    ]
    /// Symbols that mean a unit even with no number in front.
    private static let clear: Set = [
        "mL", "nL", "mM", "nM", "pM", "ng", "pg", "mg", "kg", "kb", "bp", "nmol", "pmol", "mmol", "fmol", "rpm", "kDa", "cm", "mm",
    ]

    func words(for symbol: String, isOne: Bool) -> [String]? {
        let symbol = Self.sameUnit[symbol] ?? symbol
        guard symbol != "A" else { return nil }
        let found = name(symbol, isOne) ?? Self.others[symbol].map { isOne ? $0.0 : $0.1 }
        if let found { return found.split(separator: " ").map(String.init) }
        // "mg/kg" is not in the list, but its halves are.
        let halves = symbol.split(separator: "/", maxSplits: 1).map(String.init)
        guard halves.count == 2, symbol.count <= 20, let first = words(for: halves[0], isOne: isOne),
            let second = words(for: halves[1], isOne: true) else { return nil }
        return first + ["per"] + second
    }

    static func isClear(_ symbol: String) -> Bool {
        let symbol = sameUnit[symbol] ?? symbol
        return clear.contains(symbol) || ["µ", "°"].contains(symbol.first) && symbol.count > 1
            || symbol.contains("/") && symbol.split(separator: "/").allSatisfy { isClear(String($0)) }
    }
}
