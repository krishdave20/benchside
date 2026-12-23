import Lexicon

extension IntentParser {
    /// Adds the reply to a question about `request.missing`. Returns nil if the reply does not
    /// fit anything that is missing, so the app can ask again.
    ///
    /// The unit has to be said. "Fifty" on its own is refused, because the app cannot know
    /// whether it means mg/mL or µg/mL.
    func answer(_ transcript: String, to request: CalculationRequest) -> CalculationRequest? {
        let tokens = Utterance(transcript).trimmed
        let elements = Scanner(units: UnitReader(lexicon: lexicon)).elements(tokens)
        for missing in request.missing {
            var updated = request
            switch missing {
            case .chemicalForm:
                guard let reagent = request.reagent,
                    let form = ReagentFinder.form(of: reagent, in: tokens.map(\.word))
                else { continue }
                updated.form = form
                return updated
            case .percentType:
                guard let isVolume = PercentWords.isVolume(tokens.map(\.word)) else { continue }
                updated.settlePercents(asVolume: isVolume)
                return updated
            case .field(let field):
                let values = elements.filter { !$0.isWord }
                // "It's a thousand X", where milligrams per milliliter were expected: made to be used at 1X.
                if request.kind == .workingConcentration, field == .stockConcentration, values.count == 1,
                    let fold = values[0].measurement?.candidates.first(where: { if case .foldConcentration = $0 { true } else { false } })
                {
                    var plain = CalculationRequest(kind: .dilution, reagent: request.reagent)
                    plain.known = [RecordedItem(.stockConcentration, fold, name: nil), RecordedItem(.targetConcentration, FoldConcentration(1, .fold))]
                        + request.known.filter { $0.field == .finalVolume }
                    return plain
                }
                guard values.count == 1, let value = values.first.flatMap({ read($0, as: field, in: request) })
                else { continue }
                if case .percent(let percent) = value {
                    updated.untypedPercents.append(UntypedPercent(field: field, value: percent))
                    if request.kind == .agaroseGel { updated.settlePercents(asVolume: false) }
                } else {
                    updated.known.append(RecordedItem(field, value, name: nil))
                    // A 100X stock is made to be used at 1X.
                    if field == .stockConcentration, case .foldConcentration = value, updated.missing.contains(.field(.targetConcentration)) {
                        updated.known.append(RecordedItem(.targetConcentration, FoldConcentration(1, .fold)))
                    }
                }
                return updated
            }
        }
        return nil
    }

    private func read(_ element: Element, as field: Field, in request: CalculationRequest) -> RecordedValue? {
        guard element.colloquial == nil, element.measurement?.meant == nil else { return nil }
        switch element.kind {
        case .word: return nil
        case .duration(let span, _): return field == .elapsedTime ? .time(span) : nil
        case .ratio(let one, let parts):
            return one == 1 && [.dilutionFactor, .splitRatio].contains(field)
                ? DilutionFactor(parts, .fold).recorded : nil
        case .number(let number), .count(let number, _):
            if [.wellCount, .reactions, .colonies].contains(field) { return Int(exactly: number).map { .count($0) } }
            let readings: [Field] = [.opticalDensity, .targetOpticalDensity, .firstReading, .secondReading]
            return readings.contains(field) ? OpticalDensity(number, .od600).recorded : nil
        case .measurement(let measurement):
            if [.dilutionFactor, .splitRatio].contains(field), measurement.unit.lowercased() == "fold" {
                return DilutionFactor(measurement.number, .fold).recorded
            }
            return measurement.candidates.first { fits($0, field, request) }
        }
    }

    private func fits(_ value: RecordedValue, _ field: Field, _ request: CalculationRequest) -> Bool {
        switch (field, value) {
        case (.finalVolume, .volume), (.volume, .volume), (.volumePerWell, .volume), (.volumePlated, .volume),
            (.suspensionVolume, .volume), (.stockVolume, .volume), (.mass, .mass), (.amount, .amount),
            (.speed, .speed), (.force, .force), (.rotorRadius, .length), (.concentration, .molarConcentration),
            (.percent, .percent), (.opticalDensity, .opticalDensity), (.targetOpticalDensity, .opticalDensity),
            (.firstReading, .opticalDensity), (.secondReading, .opticalDensity):
            return true
        case (.startConcentration, _):
            return AnyConcentration(value) != nil
        case (.stockConcentration, _), (.targetConcentration, _):
            if request.kind == .primerResuspension { if case .molarConcentration = value { return true } else { return false } }
            if request.kind == .workingConcentration { if case .massConcentration = value { return true } else { return false } }
            let other = request[field == .stockConcentration ? .targetConcentration : .stockConcentration]
            if case .percent = value { return request.untypedPercents.contains { $0.field != field } }
            guard let other else { return AnyConcentration(value) != nil }
            return ConcentrationPair(stock: other, target: value) != nil
        default:
            return false
        }
    }
}
