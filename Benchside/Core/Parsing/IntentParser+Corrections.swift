import Lexicon

extension IntentParser {
    /// Puts a corrected value into a calculation, as in "no, make that eighty microliters".
    ///
    /// Returns nil unless the value can only mean one of the numbers in use. With a stock and
    /// a target both in mg/mL, "make that fifty" could be either, and a wrong guess would give
    /// a wrong volume. The numbers in use include any the app filled in, such as a preset.
    func correct(_ request: CalculationRequest, with text: String) -> CalculationRequest? {
        var results: [(value: RecordedValue, request: CalculationRequest)] = []
        for item in request.known {
            var open = request
            open.known.removeAll { $0.field == item.field }
            guard var updated = answer(text, to: open) else { continue }
            if updated.untypedPercents.contains(where: { $0.field == item.field }) {
                if case .percentVolumeVolume = item.value {
                    updated.settlePercents(asVolume: true)
                } else {
                    updated.settlePercents(asVolume: false)
                }
            }
            guard let value = updated[item.field], updated.missing == request.missing else { continue }
            results.append((value, updated))
        }
        guard results.count == 1, let result = results.first else { return nil }
        let inUse = (try? request.inputs?.run().inputs) ?? request.known
        return inUse.filter { $0.value.isSameKind(as: result.value) }.count == 1 ? result.request : nil
    }

    /// The same calculation for a new volume, or nil if it has no final volume to change.
    func repeating(_ request: CalculationRequest, for volume: Volume) -> CalculationRequest? {
        let fields: [Field] = [.finalVolume, .volume]
        guard let index = request.known.firstIndex(where: { fields.contains($0.field) }) else { return nil }
        var updated = request
        updated.known[index] = RecordedItem(request.known[index].field, volume)
        return updated
    }
}

extension [ParseIssue] {
    /// Drops the questions that `value` answers. Anything else stays, so a doubtful request
    /// stays doubtful.
    func settled(by value: RecordedValue) -> [ParseIssue] {
        filter { issue in
            switch issue {
            case .ambiguousUnit(_, let candidates): !candidates.contains(value)
            case .missingUnit(let number): !value.reads(number)
            default: true
            }
        }
    }
}

extension RecordedValue {
    func isSameKind(as other: RecordedValue) -> Bool {
        guard let a = quantity, let b = other.quantity else { return false }
        return type(of: a) == type(of: b)
    }

    /// True if this is `number` in some unit: 50 µL reads 50.
    fileprivate func reads(_ number: Double) -> Bool {
        func check<Q: Quantity>(_ quantity: Q) -> Bool {
            Q.Unit.allCases.contains { abs(quantity.value(in: $0) - number) <= 1e-9 * abs(number) }
        }
        return quantity.map { check($0) } ?? false
    }
}
