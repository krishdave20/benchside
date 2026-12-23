/// Something in a result to look at twice. It is only ever said. The result stays as it is.
enum LooksOff: Hashable, Sendable {
    /// Less than any of the person's pipettes takes.
    case belowEveryPipette([RecordedItem])
    /// What goes in adds up to more than their largest tube holds.
    case overfills(total: Volume, largest: Volume)
}

extension BenchKit {
    /// Says nothing about pipettes or tubes that were never entered.
    func looksOff(_ record: CalculationRecord) -> [LooksOff] {
        var found: [LooksOff] = []
        let small = tooSmall(in: record)
        if !small.isEmpty { found.append(.belowEveryPipette(small)) }
        // With several sizes entered nobody has said which one is in use, so only the largest is
        // sure to be too small.
        if let largest = tubes.map(\.size).max(), let total = record.poured, Self.isLess(largest, total) {
            found.append(.overfills(total: total, largest: largest))
        }
        return found
    }

    private func tooSmall(in record: CalculationRecord) -> [RecordedItem] {
        guard let least = pipettes.map(\.smallest).min() else { return [] }
        // What goes into each tube on its own is an input of a master mix, and is pipetted too.
        let pipetted = record.results + record.inputs.filter { $0.field == .addedPerTube }
        return pipetted.filter { item in
            guard item.field.isPipetted, case .volume(let volume) = item.value else { return false }
            return volume.baseValue > 0 && Self.isLess(volume, least)
        }
    }
}

extension CalculationRecord {
    /// What the volumes that go into one tube come to. Nil if they don't go into one, as in a
    /// plate, or if the result is not made of volumes.
    var poured: Volume? {
        let parts: Set<Field>
        switch kind {
        case .masterMix: parts = [.componentVolume]
        case .dilution, .workingConcentration, .cultureDensity, .percentSolution:
            parts = [.stockVolume, .liquidVolume, .diluentVolume]
        case .digest: parts = [.dnaVolume, .bufferVolume, .enzymeVolume, .waterVolume]
        default: return nil
        }
        let volumes = results.compactMap { item -> Volume? in
            if parts.contains(item.field), case .volume(let volume) = item.value { volume } else { nil }
        }
        return volumes.isEmpty ? nil : volumes.reduce(Volume(0, .liters), +)
    }

    /// The warnings to show beside what looks off. A volume already named there is not named twice.
    func warnings(besides found: [LooksOff]) -> [CalculationWarning] {
        let named = found.flatMap { if case .belowEveryPipette(let items) = $0 { items } else { [RecordedItem]() } }
        return warnings.filter { warning in
            guard case .smallVolume(let field, let name, _, _) = warning else { return true }
            // A warning may leave out a name that the result has.
            return !named.contains { $0.field == field && (name == nil || $0.name == name) }
        }
    }
}
