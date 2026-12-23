import Foundation

/// Words for a calculation record and for what can go wrong with one.
struct CalculationText {
    var quantities = QuantityText()

    // MARK: Names

    func name(_ field: Field) -> String { Copy.text("field.\(field.rawValue)") }

    func spokenName(_ field: Field) -> String {
        Copy.lookup("field.spoken.\(field.rawValue)") ?? name(field)
    }

    func title(_ kind: CalculationKind, reagent: String?) -> String {
        [Copy.text("kind.\(kind.rawValue)"), reagent].compactMap(\.self).joined(separator: ", ")
    }

    /// The part of an item's name that adds something to its field and the title.
    func label(_ item: RecordedItem, reagent: String? = nil) -> String {
        guard let extra = item.name, !extra.isEmpty, extra != reagent else { return name(item.field) }
        return "\(name(item.field)), \(extra)"
    }

    // MARK: Speech

    /// Read before anything happens, so it holds every number, including ones the app filled in.
    func spokenInputs(_ record: CalculationRecord, reagent: String?) -> String {
        let items = record.inputs.map { spoken($0, reagent: reagent, precision: .input) }
        return ([title(record.kind, reagent: reagent)] + items).map { $0 + "." }.joined(separator: " ")
    }

    /// "100 X, 10 milliliters", without what each one is.
    func spokenValues(_ record: CalculationRecord) -> String {
        record.inputs.map { quantities.spoken($0.value, field: $0.field, precision: .input) }.joined(separator: ", ")
    }

    func spokenResult(_ record: CalculationRecord, reagent: String?) -> String {
        // A dilution series has a value for each well. Those are easier to read than to hear.
        let isSeries = record.kind == .serialDilution
        let aloud = record.results.filter { !(isSeries && $0.field == .concentration) }
        var sentences = aloud.map { item in
            let text = spoken(item, reagent: reagent, precision: .result) + "."
            return item.isEstimate ? "\(Copy.text("record.estimate.spoken")). \(text)" : text
        }
        if aloud.count < record.results.count { sentences.append(Copy.text("record.restOnScreen")) }
        sentences += record.warnings.map { warning($0, spoken: true) }
        return sentences.joined(separator: " ")
    }

    func spoken(_ item: RecordedItem, reagent: String?, precision: QuantityText.Precision) -> String {
        let extra = item.name.flatMap { $0.isEmpty || $0 == reagent ? nil : $0 }
        let label = [spokenName(item.field), extra].compactMap(\.self).joined(separator: ", ")
        return "\(label), \(quantities.spoken(item.value, field: item.field, precision: precision))"
    }

    // MARK: Problems

    func warning(_ warning: CalculationWarning, spoken: Bool = false) -> String {
        switch warning {
        case .smallVolume(let field, let extra, let volume, let threshold):
            let label = [name(field), extra].compactMap(\.self).joined(separator: ", ")
            func text(_ volume: Volume, _ precision: QuantityText.Precision) -> String {
                spoken
                    ? quantities.spoken(.volume(volume), field: field, precision: precision)
                    : quantities.screen(.volume(volume), field: field, precision: precision)
            }
            return Copy.text("warning.smallVolume", label, text(volume, .result), text(threshold, .input))
        case .outsideModelRange(let field):
            return Copy.text("warning.outsideModelRange", name(field))
        }
    }

    func error(_ error: CalculationError) -> String {
        switch error {
        case .notFinite(let field): Copy.text("error.notFinite", name(field))
        case .notPositive(let field): Copy.text("error.notPositive", name(field))
        case .negative(let field): Copy.text("error.negative", name(field))
        case .emptyList(let field): Copy.text("error.emptyList", name(field))
        case .targetExceedsStock: Copy.text("error.targetExceedsStock")
        case .partExceedsWhole(let part, let whole):
            Copy.text("error.partExceedsWhole", name(part), name(whole))
        case .overOneHundredPercent: Copy.text("error.overOneHundredPercent")
        case .dilutionFactorTooSmall: Copy.text("error.dilutionFactorTooSmall")
        case .doesNotFitPlate: Copy.text("error.doesNotFitPlate")
        case .noGrowth: Copy.text("error.noGrowth")
        case .chooseForm(let reagent, let options):
            Copy.text("error.chooseForm", reagent, choices(options))
        case .noMolecularWeight(let reagent): Copy.text("error.noMolecularWeight", reagent)
        case .noPreset(let reagent): Copy.text("error.noPreset", reagent)
        case .invalidBase(let base, let position):
            Copy.text("error.invalidBase", String(base), String(position))
        case .sequenceTooShort: Copy.text("error.sequenceTooShort")
        }
    }

    /// "a, b or c"
    func choices(_ options: [String]) -> String {
        options.formatted(.list(type: .or, width: .standard).locale(Locale(identifier: "en_US")))
            .replacingOccurrences(of: ", or ", with: " or ")
    }
}
