import Lexicon

/// What a spoken unit can mean.
enum UnitMeaning: Hashable, Sendable {
    case volume(Volume.Unit)
    case mass(Mass.Unit)
    case amount(Amount.Unit)
    case molar(MolarConcentration.Unit)
    case time(TimeSpan.Unit)
    case length(Length.Unit)
    case fold, percent, celsius, od600, rpm, timesGravity

    func value(_ number: Double) -> RecordedValue {
        switch self {
        case .volume(let unit): .volume(Volume(number, unit))
        case .mass(let unit): .mass(Mass(number, unit))
        case .amount(let unit): .amount(Amount(number, unit))
        case .molar(let unit): .molarConcentration(MolarConcentration(number, unit))
        case .time(let unit): .time(TimeSpan(number, unit))
        case .length(let unit): .length(Length(number, unit))
        case .fold: .foldConcentration(FoldConcentration(number, .fold))
        case .percent: .percent(number)
        case .celsius: .temperature(Temperature(number, .celsius))
        case .od600: .opticalDensity(OpticalDensity(number, .od600))
        case .rpm: .speed(RotationalSpeed(number, .rpm))
        case .timesGravity: .force(CentrifugalForce(number, .timesGravity))
        }
    }

    /// "Mikes per mil" can only be a mass per volume, so the second unit settles the first.
    func value(_ number: Double, per other: UnitMeaning) -> RecordedValue? {
        guard case .volume(let volume) = other else { return nil }
        return switch self {
        case .mass(let unit):
            .massConcentration(MassConcentration(baseValue: number * unit.scale / volume.scale))
        case .amount(let unit):
            .molarConcentration(MolarConcentration(baseValue: number * unit.scale / volume.scale))
        default: nil
        }
    }
}

/// Things that are counted, so a number in front of them is not a quantity.
enum CountNoun: String, Hashable, Sendable {
    case cycles, times, reactions, wells, colonies
}

struct UnitReader: Sendable {
    struct Reading {
        var meanings: [UnitMeaning]
        var end: Int
        /// The word that was probably meant, if the recognizer wrote a common mishearing.
        var meant: String?
    }

    let lexicon: LabLexicon

    /// Units whose symbols differ only by case, or that the lexicon does not have.
    /// Recognizers often write "mM" as "mm", so those stay open until the context settles them.
    private static let symbols: [String: [UnitMeaning]] = [
        "M": [.molar(.molar)], "m": [.molar(.molar), .time(.minutes)],
        "mM": [.molar(.millimolar)], "mm": [.length(.millimeters), .molar(.millimolar)],
        "um": [.molar(.micromolar)], "\u{00B5}m": [.molar(.micromolar)], "\u{03BC}m": [.molar(.micromolar)],
        "nm": [.molar(.nanomolar)], "pM": [.molar(.picomolar)],
        "G": [.timesGravity], "°": [.celsius], "%": [.percent],
        "C": [.celsius], "c": [.celsius], "centigrade": [.celsius],
        "percent": [.percent], "cent": [.percent],
        "nL": [.volume(.nanoliters)], "nl": [.volume(.nanoliters)],
        "kg": [.mass(.kilograms)], "pg": [.mass(.picograms)], "fmol": [.amount(.femtomoles)],
        "cm": [.length(.centimeters)], "centimeter": [.length(.centimeters)],
        "centimeters": [.length(.centimeters)], "centimetre": [.length(.centimeters)],
        "centimetres": [.length(.centimeters)], "millimeter": [.length(.millimeters)],
        "millimeters": [.length(.millimeters)], "millimetre": [.length(.millimeters)],
        "millimetres": [.length(.millimeters)],
    ]

    private static let times: [String: TimeSpan.Unit] = [
        "s": .seconds, "sec": .seconds, "secs": .seconds, "second": .seconds, "seconds": .seconds,
        "min": .minutes, "mins": .minutes, "minute": .minutes, "minutes": .minutes,
        "h": .hours, "hr": .hours, "hrs": .hours, "hour": .hours, "hours": .hours,
        "d": .days, "day": .days, "days": .days,
    ]

    private static let counts: [String: CountNoun] = [
        "cycle": .cycles, "cycles": .cycles, "times": .times, "reaction": .reactions,
        "reactions": .reactions, "rxn": .reactions, "rxns": .reactions, "well": .wells,
        "wells": .wells, "colony": .colonies, "colonies": .colonies,
    ]

    /// Only checked straight after a number.
    private static let mishearings: [String: (meant: String, meanings: [UnitMeaning])] = [
        "meals": ("mL", [.volume(.milliliters)]), "miles": ("mL", [.volume(.milliliters)]),
        "mails": ("mL", [.volume(.milliliters)]), "males": ("mL", [.volume(.milliliters)]),
        "likes": ("µL", [.volume(.microliters), .mass(.micrograms)]),
        "bikes": ("µL", [.volume(.microliters), .mass(.micrograms)]),
        "mice": ("µL", [.volume(.microliters), .mass(.micrograms)]),
        "mower": ("M", [.molar(.molar)]), "dollar": ("M", [.molar(.molar)]),
        "micro miller": ("µM", [.molar(.micromolar)]), "micro mower": ("µM", [.molar(.micromolar)]),
        "milli miller": ("mM", [.molar(.millimolar)]), "milli mower": ("mM", [.molar(.millimolar)]),
        "centimetric": ("cm", [.length(.centimeters)]),
    ]

    static func time(_ token: Token) -> TimeSpan.Unit? { times[token.word] }

    static func count(_ token: Token) -> CountNoun? { counts[token.word] }

    /// Reads a unit, taking the longest name that fits: "times g" before "times".
    func read(_ tokens: [Token], at start: Int) -> Reading? {
        guard start < tokens.count else { return nil }
        if tokens[start].word == "per", start + 1 < tokens.count, tokens[start + 1].word == "cent" {
            return Reading(meanings: [.percent], end: start + 2)
        }
        for length in [4, 3, 2] where start + length <= tokens.count {
            // The lexicon ignores symbols, so "mg /" would match "mg" and lose the slash.
            guard !tokens[start..<start + length].contains(where: { "/%^".contains($0.text) }) else { continue }
            let phrase = tokens[start..<start + length].map(\.text).joined(separator: " ")
            let meanings = meanings(of: phrase)
            if !meanings.isEmpty { return Reading(meanings: meanings, end: start + length) }
        }
        let token = tokens[start]
        guard token.word != "cent" else { return nil }
        let single = Self.symbols[token.text] ?? Self.times[token.word].map { [.time($0)] } ?? meanings(of: token.text)
        if !single.isEmpty { return Reading(meanings: single, end: start + 1) }
        for length in [2, 1] where start + length <= tokens.count {
            let phrase = tokens[start..<start + length].map(\.word).joined(separator: " ")
            guard let heard = Self.mishearings[phrase] else { continue }
            return Reading(meanings: heard.meanings, end: start + length, meant: heard.meant)
        }
        return nil
    }

    private func meanings(of phrase: String) -> [UnitMeaning] {
        lexicon.terms(matching: phrase).filter { $0.category == .unit }.compactMap { term in
            switch term.canonical {
            case "X": .fold
            case "°C": .celsius
            case "OD600": .od600
            case "rpm": .rpm
            case "rcf": .timesGravity
            default:
                Volume.Unit(rawValue: term.canonical).map(UnitMeaning.volume)
                    ?? Mass.Unit(rawValue: term.canonical).map(UnitMeaning.mass)
                    ?? Amount.Unit(rawValue: term.canonical).map(UnitMeaning.amount)
                    ?? MolarConcentration.Unit(rawValue: term.canonical).map(UnitMeaning.molar)
            }
        }
    }
}
