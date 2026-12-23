import Foundation

/// Turns a value into words: symbols for the screen, full unit names for speech and VoiceOver.
struct QuantityText {
    /// Inputs are shown as given. Results are rounded for reading; the record keeps them exact.
    enum Precision {
        case input, result

        var digits: Int { self == .input ? 6 : 4 }
    }

    var locale: Locale = .autoupdatingCurrent

    func screen(_ value: RecordedValue, field: Field, precision: Precision = .input) -> String {
        text(value, field: field, precision: precision, spoken: false)
    }

    func spoken(_ value: RecordedValue, field: Field, precision: Precision = .input) -> String {
        text(value, field: field, precision: precision, spoken: true)
    }

    private func text(_ value: RecordedValue, field: Field, precision: Precision, spoken: Bool) -> String {
        let digits = precision.digits
        switch value {
        case .text(let text):
            // VoiceOver would try to say a sequence as a word.
            let isSequence = field == .sequence || field == .reverseComplement
            return spoken && isSequence ? text.map(String.init).joined(separator: " ") : text
        case .count(let count): return count.formatted(.number.locale(locale))
        case .ratio(let ratio): return number(ratio, digits)
        case .percent(let percent): return Copy.text(spoken ? "value.percent.spoken" : "value.percent", number(percent, digits))
        case .time(let time): return duration(time, spoken: spoken)
        case .opticalDensity(let reading):
            // The field name already says OD600.
            return number(reading.baseValue, digits)
        case .absorbance(let reading): return number(reading.baseValue, digits)
        case .dilutionFactor(let factor) where field == .splitRatio:
            return Copy.text(spoken ? "value.ratio.spoken" : "value.ratio", number(factor.baseValue, digits))
        case .cellDensity(let cells): return large(cells, spoken: spoken, digits)
        case .colonyDensity(let colonies): return large(colonies, spoken: spoken, digits)
        case .coloniesPerMass(let colonies): return large(colonies, spoken: spoken, digits)
        case .surfaceDensity(let cells): return large(cells, spoken: spoken, digits)
        case .temperature(let temperature):
            return with(unit: "°C", temperature.baseValue.formatted(
                .number.precision(.fractionLength(0...1)).locale(locale)), spoken: spoken)
        default:
            guard let quantity = value.quantity else { return "" }
            return measured(quantity, field: field, digits, spoken: spoken)
        }
    }

    // MARK: Units

    /// Units that are correct but are not the ones people write by default.
    private static let unusual: Set = ["g/L", "µg/µL", "mm²"]

    private func measured<Q: Quantity>(_ quantity: Q, field: Field, _ digits: Int, spoken: Bool) -> String {
        guard let unit = bestUnit(quantity, field: field) else { return "" }
        return with(unit: unit.rawValue, number(quantity.value(in: unit), digits), spoken: spoken)
    }

    private func bestUnit<Q: Quantity>(_ quantity: Q, field: Field) -> Q.Unit? {
        // The same number is ng/µL for DNA and µg/mL for an antibiotic.
        let avoided = Self.unusual.union(field == .dnaConcentration ? ["µg/mL"] : ["ng/µL"])
        let units = Q.Unit.allCases.filter { !avoided.contains($0.rawValue) }.sorted { $0.scale > $1.scale }
        // The largest unit that keeps the number at 1 or more. The margin is for values such
        // as 0.99999999, which are 1 before rounding error.
        // Pipettes are marked in µL, so 0.5 µL stays 0.5 µL and does not become 500 nL. An enzyme
        // at 0.5 U/µL stays that too, and a weaker one is in U/mL.
        return units.first { unit in
            abs(quantity.value(in: unit)) >= (["µL", "U/µL"].contains(unit.rawValue) ? 0.1 : 1) - 1e-9
        } ?? (quantity.baseValue == 0 ? units.first : units.last)
    }

    /// For a spreadsheet: a plain number a formula can use, with its unit beside it. The unit is the
    /// one on the screen, except that a time is in minutes. Nil for text.
    func cells(_ value: RecordedValue, field: Field) -> (number: String, unit: String)? {
        func plain(_ value: Double) -> String {
            value.formatted(.number.precision(.significantDigits(1...10)).grouping(.never).locale(Locale(identifier: "en_US_POSIX")))
        }
        func split<Q: Quantity>(_ quantity: Q) -> (number: String, unit: String)? {
            bestUnit(quantity, field: field).map { (plain(quantity.value(in: $0)), $0.rawValue) }
        }
        switch value {
        case .text: return nil
        case .count(let count): return (String(count), "")
        case .ratio(let ratio): return (plain(ratio), "")
        case .percent(let percent): return (plain(percent), "%")
        case .time(let time): return (plain(time.value(in: .minutes)), "min")
        case .temperature(let temperature): return (plain(temperature.baseValue), "°C")
        case .opticalDensity(let reading): return (plain(reading.baseValue), "OD600")
        case .absorbance(let reading): return (plain(reading.baseValue), "")
        default: return value.quantity.flatMap { split($0) }
        }
    }

    func with(unit: String, _ number: String, spoken: Bool) -> String {
        if spoken {
            return "\(number) \(Copy.text("unit.\(unit).\(number == "1" ? "one" : "other")"))"
        }
        // "100X", "100-fold" and "1% w/v" are written closed up.
        let isClosed = unit == "X" || unit.hasPrefix("-") || unit.hasPrefix("%") || unit.hasPrefix("/")
        return isClosed ? number + unit : "\(number)\u{00A0}\(unit)"
    }

    // MARK: Numbers

    func number(_ value: Double, _ digits: Int = Precision.input.digits) -> String {
        value.formatted(.number.precision(.significantDigits(1...digits)).locale(locale))
    }

    /// Counts per volume run to millions. The screen shows 8 × 10⁸ and speech says the number.
    private func large<Q: Quantity>(_ quantity: Q, spoken: Bool, _ digits: Int) -> String {
        guard let unit = Q.Unit.allCases.first else { return "" }
        let value = quantity.value(in: unit)
        guard !spoken, value >= 10_000, value.isFinite else {
            return with(unit: unit.rawValue, number(value, digits), spoken: spoken)
        }
        var exponent = Int(log10(value))
        var mantissa = number(value / pow(10, Double(exponent)), digits)
        if mantissa == "10" {
            mantissa = "1"
            exponent += 1
        }
        let raised = String(exponent).map { String(Self.superscripts[$0] ?? $0) }.joined()
        return with(unit: unit.rawValue, "\(mantissa) × 10\(raised)", spoken: false)
    }

    private static let superscripts: [Character: Character] = [
        "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹",
    ]

    /// "1 h 30 min" and "23 min 24 s".
    private func duration(_ time: TimeSpan, spoken: Bool) -> String {
        let seconds = time.value(in: .seconds)
        guard seconds >= 60, seconds < 1e9 else { return with(unit: "s", number(seconds, 4), spoken: spoken) }
        let total = Int(seconds.rounded())
        let parts = [(total / 3600, "h"), (total % 3600 / 60, "min"), (total % 60, "s")]
        return parts.filter { $0.0 > 0 }.map { with(unit: $0.1, String($0.0), spoken: spoken) }.joined(separator: " ")
    }
}
