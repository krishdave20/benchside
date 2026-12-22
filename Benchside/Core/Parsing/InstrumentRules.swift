/// Centrifuge, optical density, counting and series.
struct InstrumentRules: Sendable {
    // MARK: Centrifuge and optical density

    func centrifuge(_ elements: [Element]) -> CalculationDraft? {
        var draft = CalculationDraft(.centrifuge, elements)
        take(.speed, in: &draft) { if case .speed = $0 { $0 } else { nil } }
        if draft.request[.speed] == nil {
            take(.force, in: &draft) { if case .force = $0 { $0 } else { nil } }
        }
        take(.rotorRadius, in: &draft) { if case .length = $0 { $0 } else { nil } }
        return draft.used.isEmpty ? nil : draft
    }

    func cultureDensity(_ elements: [Element]) -> CalculationDraft? {
        var draft = CalculationDraft(.cultureDensity, elements)
        var readings = readings(draft)
        let target = readings.first { ["to", "reach"].contains(draft.word(before: $0.index)) }
        readings.removeAll { $0.index == target?.index }
        if let culture = readings.first {
            draft.set(.opticalDensity, culture.value.recorded, from: culture.index)
        }
        if let target = target ?? readings.dropFirst().first {
            draft.set(.targetOpticalDensity, target.value.recorded, from: target.index)
        }
        // "How many cells in 5 mL" is not a dilution. The volume is reported as unused.
        let isCount = draft.says("cells") && draft.request[.targetOpticalDensity] == nil
        if !isCount, let volume = draft.volumes().first { draft.setVolume(.finalVolume, volume) }
        return draft
    }

    func growth(_ elements: [Element]) -> CalculationDraft? {
        var draft = CalculationDraft(.growth, elements)
        for (field, reading) in zip([Field.firstReading, .secondReading], readings(draft)) {
            draft.set(field, reading.value.recorded, from: reading.index)
        }
        if let index = elements.firstIndex(where: { $0.duration != nil }), let span = elements[index].duration {
            draft.set(.elapsedTime, .time(span), from: index)
        }
        return draft.used.isEmpty ? nil : draft
    }

    /// Readings with "OD", and bare numbers after "from", "to" or "and", as in "OD 2.5 to 0.05".
    private func readings(_ draft: CalculationDraft) -> [(index: Int, value: OpticalDensity)] {
        draft.elements.indices.compactMap { index in
            let element = draft.elements[index]
            if case .opticalDensity(let reading)? = element.measurement?.candidates.first { return (index, reading) }
            guard let number = element.number, ["from", "to", "and", "between"].contains(draft.word(before: index))
            else { return nil }
            return (index, OpticalDensity(number, .od600))
        }
    }

    // MARK: Series, mixes and counting

    func serialDilution(_ elements: [Element]) -> CalculationDraft? {
        var draft = CalculationDraft(.serialDilution, elements)
        takeFactor(.dilutionFactor, in: &draft)
        take(.startConcentration, in: &draft) { value in
            switch value {
            case .massConcentration, .molarConcentration, .foldConcentration: value
            default: nil
            }
        }
        takeCount(.wellCount, .wells, in: &draft)
        if let volume = draft.volumes().first { draft.setVolume(.volumePerWell, volume) }
        return draft
    }

    func masterMix(_ elements: [Element]) -> CalculationDraft? {
        var draft = CalculationDraft(.masterMix, elements)
        takeCount(.reactions, .reactions, in: &draft)
        if draft.request[.reactions] == nil,
            let index = elements.firstIndex(where: { $0.number != nil }), let number = elements[index].number,
            ["samples", "tubes", "sample"].contains(draft.word(after: index)), let count = Int(exactly: number)
        {
            draft.set(.reactions, .count(count), from: index)
        }
        return draft
    }

    func colonyCount(_ elements: [Element]) -> CalculationDraft? {
        var draft = CalculationDraft(.colonyCount, elements)
        takeCount(.colonies, .colonies, in: &draft)
        if let volume = draft.volumes().first { draft.setVolume(.volumePlated, volume) }
        takeFactor(.dilutionFactor, in: &draft)
        if draft.request[.dilutionFactor] == nil {
            if draft.says("undiluted") {
                draft.request.known.append(RecordedItem(.dilutionFactor, DilutionFactor.none))
            } else if let index = elements.firstIndex(where: { ($0.number ?? 0) > 0 && ($0.number ?? 1) < 1 }),
                let number = elements[index].number
            {
                // A 10⁻⁵ dilution is a 100,000-fold dilution.
                draft.set(.dilutionFactor, DilutionFactor((1 / number).rounded(), .fold).recorded, from: index)
            }
        }
        return draft.used.isEmpty ? nil : draft
    }

    func split(_ elements: [Element]) -> CalculationDraft? {
        var draft = CalculationDraft(.split, elements)
        takeFactor(.splitRatio, in: &draft)
        let volumes = draft.volumes()
        let final = volumes.first { ["into", "in"].contains(draft.word(before: $0.index)) }
        if let suspension = volumes.first(where: { $0.index != final?.index }) {
            draft.setVolume(.suspensionVolume, suspension)
        }
        if let final { draft.setVolume(.finalVolume, final) }
        return draft.used.isEmpty ? nil : draft
    }

    func primerResuspension(_ elements: [Element]) -> CalculationDraft? {
        var draft = CalculationDraft(.primerResuspension, elements)
        take(.amount, in: &draft) { if case .amount = $0 { $0 } else { nil } }
        take(.targetConcentration, in: &draft) { if case .molarConcentration = $0 { $0 } else { nil } }
        return draft.used.isEmpty ? nil : draft
    }

    // MARK: Helpers

    private func take(_ field: Field, in draft: inout CalculationDraft, _ read: (RecordedValue) -> RecordedValue?) {
        guard let found = draft.candidates(read).first else { return }
        draft.set(field, found.value, from: found.index)
        // Grams and × g, or mm and mM, are settled by the kind of calculation.
        if case .molarConcentration = found.value { draft.assumeUnit(found.index, found.value) }
    }

    private func takeCount(_ field: Field, _ noun: CountNoun, in draft: inout CalculationDraft) {
        for (index, element) in draft.elements.enumerated() {
            guard case .count(let number, noun) = element.kind, let count = Int(exactly: number) else { continue }
            draft.set(field, .count(count), from: index)
            return
        }
    }

    /// "1:4", "one to four", "one in ten", "tenfold" or "1000 fold".
    func takeFactor(_ field: Field, in draft: inout CalculationDraft) {
        for (index, element) in draft.elements.enumerated() where !draft.used.contains(index) {
            if case .ratio(1, let parts) = element.kind {
                draft.set(field, DilutionFactor(parts, .fold).recorded, from: index)
                return
            }
            if let measurement = element.measurement, measurement.unit.lowercased() == "fold" {
                draft.set(field, DilutionFactor(measurement.number, .fold).recorded, from: index)
                return
            }
            if element.number == 1, index + 2 < draft.elements.count,
                ["to", "in"].contains(draft.elements[index + 1].text), let parts = draft.elements[index + 2].number
            {
                draft.used.formUnion([index, index + 1])
                draft.set(field, DilutionFactor(parts, .fold).recorded, from: index + 2)
                return
            }
        }
    }
}
