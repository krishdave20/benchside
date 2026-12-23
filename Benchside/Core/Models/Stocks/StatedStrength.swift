import Foundation

/// How strong something says it is, reduced to what can be compared: 5 µg/µL and 5 mg/mL agree.
struct StatedStrength: Hashable, Sendable {
    enum Kind: Hashable, Sendable { case mass, molar, fold, activity, percent }

    let kind: Kind
    let base: Double
    /// Only for a percentage. Nil if it does not say by weight or by volume.
    var isByVolume: Bool?

    /// Nil for anything that is not a strength.
    init?(_ value: RecordedValue) {
        switch value {
        case .massConcentration(let it): (kind, base) = (.mass, it.baseValue)
        case .molarConcentration(let it): (kind, base) = (.molar, it.baseValue)
        case .foldConcentration(let it): (kind, base) = (.fold, it.baseValue)
        case .activityConcentration(let it): (kind, base) = (.activity, it.baseValue)
        case .percentWeightVolume(let it): (kind, base, isByVolume) = (.percent, it.value(in: .percent), false)
        case .percentVolumeVolume(let it): (kind, base, isByVolume) = (.percent, it.value(in: .percent), true)
        default: return nil
        }
    }

    /// "70%", with nothing said about weight or volume.
    init(percent: Double) { (kind, base, isByVolume) = (.percent, percent, nil) }

    /// Two kinds are never compared, because mg/mL and mM need a molecular weight in between.
    func agrees(with other: StatedStrength) -> Bool {
        guard kind == other.kind, abs(base - other.base) <= 1e-6 * max(abs(base), abs(other.base)) else { return false }
        guard let isByVolume, let others = other.isByVolume else { return true }
        return isByVolume == others
    }
}

/// A name as it is written, taken apart: "10x TBE" is TBE at 10X.
struct StatedName: Hashable, Sendable {
    /// Without the strengths.
    let name: String
    let strengths: [StatedStrength]
    /// Plus and minus signs that belong to the name, as in "PBS (+)".
    let signs: String

    init(_ written: String) {
        // Turns "MgCl₂" into "MgCl2".
        let text = written.precomposedStringWithCompatibilityMapping
        signs = Self.signs(in: text)
        (name, strengths) = Self.takeStrengths(from: text)
    }

    /// Every strength in a sentence, such as the notes of a material.
    static func strengths(in text: String) -> [StatedStrength] {
        takeStrengths(from: text.precomposedStringWithCompatibilityMapping).1
    }

    // A number and a unit that belong together. Part of a range, a ratio or a longer number does not
    // count, and stays in the name. Capitals matter: M is molar and m is not.
    private static let pattern = try? NSRegularExpression(pattern: """
        (?<![\\w.,/:×–−-])(\\d+(?:\\.\\d+)?)\\s*\
        (mg/m[Ll]|[uµμ]g/m[Ll]|ng/m[Ll]|[uµμ]g/[uµμ][Ll]|ng/[uµμ][Ll]|g/[Ll]|U/[uµμ][Ll]|U/m[Ll]|[mnuµμ]M|M|[xX×]\
        |%(?:\\s*\\(?\\s*[wv]\\s*/\\s*v\\s*\\)?)?)(?![\\w/%])
        """)

    private static func takeStrengths(from text: String) -> (String, [StatedStrength]) {
        // Most names have no number, and this runs for every bottle.
        guard text.contains(where: \.isNumber), let pattern else { return (text, []) }
        var rest = text
        var found: [StatedStrength] = []
        let whole = NSRange(text.startIndex..., in: text)
        for match in pattern.matches(in: text, range: whole).reversed() {
            guard let numberRange = Range(match.range(at: 1), in: text), let unitRange = Range(match.range(at: 2), in: text),
                let place = Range(match.range, in: rest), let number = Double(text[numberRange]),
                let strength = strength(number, String(text[unitRange])) else { continue }
            rest.replaceSubrange(place, with: " ")
            found.insert(strength, at: 0)
        }
        return (rest, found)
    }

    private static func strength(_ number: Double, _ unit: String) -> StatedStrength? {
        if unit.hasPrefix("%") {
            let letter = unit.first { "wv".contains($0) }
            guard let letter else { return number > 0 ? StatedStrength(percent: number) : nil }
            return label(number, letter == "v" ? .percentVolumeVolume : .percentWeightVolume)
        }
        if ["x", "X", "×"].contains(unit) { return label(number, .fold) }
        // The label writes the micro sign one way and liters with a capital.
        let plain = unit.replacing("\u{03BC}", with: "\u{00B5}").replacing("u", with: "\u{00B5}").replacing("l", with: "L")
        return LabelConcentration.Unit(rawValue: plain).flatMap { label(number, $0) }
    }

    private static func label(_ number: Double, _ unit: LabelConcentration.Unit) -> StatedStrength? {
        (try? LabelConcentration(number, unit)).flatMap { StatedStrength($0.value) }
    }

    private static func signs(in text: String) -> String {
        let all = Array(text)
        return all.indices.reduce(into: "") { signs, index in
            let next = index + 1 < all.count ? all[index + 1] : nil
            if all[index] == "+" { signs += "+" }
            // The hyphen in "Tris-HCl" and a dash between words are not a minus.
            if ["-", "−"].contains(all[index]), next.map({ !$0.isLetter && !$0.isNumber && !$0.isWhitespace }) ?? true { signs += "-" }
        }
    }
}
