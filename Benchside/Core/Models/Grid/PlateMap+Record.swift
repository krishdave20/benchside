/// What a plate says about itself: how many reactions it takes, and what goes in the Notebook.
extension PlateMap {
    /// Samples that have no wells yet.
    var unplaced: [Sample] {
        let placed = Set(painted.values)
        return samples.filter { !placed.contains($0.id) }
    }

    /// One for each painted well, so replicates and controls count because they have wells of their own.
    /// Nil while a sample has no wells, or nothing is painted, because the number would be a guess.
    var reactions: Int? { painted.isEmpty || !unplaced.isEmpty ? nil : painted.count }

    /// Once every well on the map is filled: how many, and what is in which.
    var record: CalculationRecord? {
        guard isDone, !plan.isEmpty else { return nil }
        return written([RecordedItem(.wellsFilled, .count(plan.count))])
    }

    /// The plate as it is right now. It says how many wells are planned and which ones have been filled,
    /// so a plan never looks like a finished plate. Nil if there is nothing on it.
    var layout: CalculationRecord? {
        if let record { return record }
        let filled = filled
        guard !painted.isEmpty || !filled.isEmpty else { return nil }
        let planned = painted.isEmpty ? [] : [RecordedItem(.wellsPlanned, .count(painted.count))]
        let count = RecordedItem(.wellsFilled, .count(filled.count))
        guard !filled.isEmpty else { return written(planned + [count]) }
        return written([count, RecordedItem(.filledSoFar, .text(WellRanges.text(Array(filled))))] + planned)
    }

    private func written(_ counts: [RecordedItem]) -> CalculationRecord {
        let contents = samples.compactMap { sample -> RecordedItem? in
            let wells = painted.filter { $0.value == sample.id }.map(\.key)
            return wells.isEmpty ? nil : RecordedItem(.wells, .text(WellRanges.text(wells)), name: sample.name)
        }
        let label = name.nilIfBlank.map { [RecordedItem(.label, .text($0))] } ?? []
        let each = volume.map { [RecordedItem(.volumePerWell, $0)] } ?? []
        return CalculationRecord(
            kind: .plateMap,
            inputs: label + [RecordedItem(.rows, .count(shape.rows)), RecordedItem(.columns, .count(shape.columns))] + each,
            formula: "", results: counts + contents, warnings: [])
    }
}
