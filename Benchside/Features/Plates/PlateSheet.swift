import Foundation

/// A plate or rack as it is saved: the map, and which screen it was left on.
struct PlateSheet: Identifiable, Codable, Equatable, Sendable {
    enum Stage: String, Codable, Sendable {
        case setup, painting, filling
    }

    var map: PlateMap
    var stage = Stage.setup
    var kept = NotebookMark()
    /// The last tap at the bench. Nil in plates saved before this was kept.
    private(set) var touched: Date?
    /// Which tubes have their name on the cap, and the name that was written. Nil in older plates.
    private(set) var capped: [PlateMap.Sample.ID: String]?

    var id: UUID { map.id }

    init(shape: GridShape) { map = PlateMap(shape: shape) }

    /// A plate for tubes from the labels page, where the first few may have their caps written already.
    init(shape: GridShape, name: String, tubes: [String], written: Int) {
        self.init(shape: shape)
        map.name = name.trimmed
        map.addSamples(named: tubes)
        capped = Dictionary(uniqueKeysWithValues: map.samples.prefix(max(written, 0)).map { ($0.id, $0.name) })
    }

    /// Laid out from these tubes and not used yet, so the same tubes don't make a second plate.
    func isWaiting(for tubes: [String]) -> Bool {
        map.marks.isEmpty && map.samples.map(\.name) == tubes.compactMap(\.nilIfBlank)
    }

    /// False again once a sample gets another name.
    func isCapped(_ sample: PlateMap.Sample) -> Bool { capped?[sample.id] == sample.name }

    /// Caps are written in order, so this one and all before it are done. A done one is taken back.
    mutating func tapCap(_ sample: PlateMap.Sample) {
        var caps = capped ?? [:]
        if isCapped(sample) {
            caps[sample.id] = nil
        } else if let index = map.samples.firstIndex(where: { $0.id == sample.id }) {
            for done in map.samples[...index] { caps[done.id] = done.name }
        }
        capped = caps
    }

    /// Typed in µL. Nil for nothing, and for anything that is not a volume.
    static func volume(typed: String, locale: Locale = .autoupdatingCurrent) -> Volume? {
        NumberEntry.read(typed, locale: locale).flatMap { $0 > 0 && $0.isFinite ? Volume($0, .microliters) : nil }
    }

    /// Marks a well as filled, or takes the mark away.
    mutating func tap(_ well: Well, at date: Date = .now) -> Bool {
        guard map.toggle(well) else { return false }
        touched = date
        return true
    }

    /// Takes back the last tap.
    mutating func back(at date: Date = .now) -> Well? {
        guard let well = map.undo() else { return nil }
        touched = date
        return well
    }

    /// The same plate for the next reagent. It is a new entry in the Notebook too. The volume was for
    /// the last reagent, and an old one next to a well could pass for the new one.
    mutating func startAgain() {
        map.clearMarks()
        map.volume = nil
        touched = nil
        kept = NotebookMark()
    }
}

/// Words for a plate.
struct PlateText {
    /// "96 wells" for a plate somebody can buy, "4 × 6" for a rack.
    func size(_ shape: GridShape) -> String {
        PlateFormat(shape) == nil
            ? Copy.text("plate.size.own", String(shape.rows), String(shape.columns))
            : Copy.text("plate.size.wells", String(shape.count))
    }

    /// "Control, 10 µL": what goes into this well, as far as it is written down.
    func contents(of well: Well, _ map: PlateMap, spoken: Bool = false) -> String? {
        let parts = [map.sample(in: well)?.name, map.volume.map { volume($0, spoken: spoken) }].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    func volume(_ volume: Volume, spoken: Bool = false) -> String {
        let text = QuantityText()
        return spoken ? text.spoken(.volume(volume), field: .volumePerWell) : text.screen(.volume(volume), field: .volumePerWell)
    }

    func title(_ map: PlateMap) -> String { map.name.nilIfBlank ?? size(map.shape) }

    /// The note says which plate it is about.
    func note(_ words: String, about map: PlateMap) -> String {
        Copy.text("plate.saw.note", map.name.nilIfBlank ?? Copy.text("plate.saw.unnamed", size(map.shape)), words.trimmed)
    }

    func progress(_ map: PlateMap) -> String {
        let (plan, filled) = (map.plan, map.filled)
        return Copy.text("plate.progress", String(plan.count(where: filled.contains)), String(plan.count))
    }

    func problem(_ problem: PlateMap.Problem) -> String {
        switch problem {
        case .alreadyFilled(let wells): Copy.text("plate.problem.filled", WellRanges.text(wells))
        case .doesNotFit(let needed, let free): Copy.text("plate.problem.full", String(needed), String(free))
        case .nothingToPlace: Copy.text("plate.problem.nothing")
        }
    }
}

extension GridShape {
    /// A common rack to begin with. The size can be changed on the plate's own page.
    static let rack = GridShape(rows: 4, columns: 6)
}

extension PlateFormat {
    init?(_ shape: GridShape) {
        guard let format = PlateFormat(rawValue: shape.count), format.shape == shape else { return nil }
        self = format
    }

    var shape: GridShape { GridShape(rows: rows, columns: columns) }
}

/// What a tap paints.
enum PlateBrush: String, CaseIterable, Identifiable {
    case well, row, column
    var id: Self { self }

    func wells(at well: Well, on shape: GridShape) -> [Well] {
        switch self {
        case .well: [well]
        case .row: (0..<shape.columns).map { Well(row: well.row, column: $0) }
        case .column: (0..<shape.rows).map { Well(row: $0, column: well.column) }
        }
    }
}
