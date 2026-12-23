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

    var id: UUID { map.id }

    init(shape: GridShape) { map = PlateMap(shape: shape) }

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
