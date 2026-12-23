import Foundation

/// A mix among other mixes, and next to the plate it is for. No views, so tests reach it.
extension MixSheet {
    /// For a plate whose wells are all given out. The reagents can come from an earlier mix. The extra is
    /// never made up: it comes from that mix, or the person still types it.
    init?(for plate: PlateMap, like earlier: MixSheet? = nil) {
        guard let wells = plate.reactions else { return nil }
        self.init()
        name = plate.name.nilIfBlank
        self.plate = plate.id
        reactions = String(wells)
        guard let earlier else { return }
        reagents = earlier.reagents.filter { !$0.isBlank }
        (extra, extraKind) = (earlier.extra, earlier.extraKind)
    }

    /// For a text field, which has no word for "none".
    var typedName: String {
        get { name ?? "" }
        set { name = newValue.isEmpty ? nil : newValue }
    }

    var title: String { name?.nilIfBlank ?? Copy.text("mix.title") }

    /// The last time anybody did something with it.
    var lastUsed: Date { [used, touched].compactMap(\.self).max() ?? .distantPast }

    /// The plate's wells and this mix's reactions, if both are known and they differ. More or fewer can be
    /// right, so it is only said.
    func mismatch(with plate: PlateMap, locale: Locale = .autoupdatingCurrent) -> (wells: Int, reactions: Int)? {
        guard let wells = plate.reactions, let count = NumberEntry.count(reactions, locale: locale), count != wells else { return nil }
        return (wells, count)
    }

    /// What goes in the Notebook. The name is on it, as it is for a plate.
    func entry(_ plan: Plan) -> LoggedCalculation {
        guard let name = name?.nilIfBlank else { return LoggedCalculation(plan.record) }
        let made = plan.record
        return LoggedCalculation(CalculationRecord(
            kind: made.kind, inputs: [RecordedItem(.label, .text(name))] + made.inputs, formula: made.formula,
            results: made.results, warnings: made.warnings))
    }
}

extension MixSheet.Plan {
    /// "2 of 4 in"
    func progress(of mix: MixSheet) -> String {
        Copy.text("mix.count", String(rows.count { mix.state(of: $0) == .isIn }), String(rows.count))
    }

    /// The mix for one well, without what is added to each tube by itself.
    var perWell: Volume? {
        guard case .volume(let volume)? = record.results.first(where: { $0.field == .mixPerTube })?.value else { return nil }
        return volume
    }
}

extension [MixSheet] {
    /// The one used last comes first. Mixes from before that was kept go by when they were made.
    var latestFirst: [MixSheet] {
        enumerated().sorted { ($0.element.lastUsed, $0.offset) > ($1.element.lastUsed, $1.offset) }.map(\.element)
    }

    func latest(for plate: UUID) -> MixSheet? { latestFirst.first { $0.plate == plate } }

    /// Mixes to take the reagents from, each title once.
    func toCopy(most: Int = 5) -> [MixSheet] {
        var seen: Set<String> = []
        return Array(latestFirst.filter { mix in !mix.reagents.allSatisfy(\.isBlank) && seen.insert(mix.title).inserted }.prefix(most))
    }
}
