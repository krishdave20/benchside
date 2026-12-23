import Foundation

/// What goes where on a plate or rack, and which wells already have it. With no samples on it, it
/// only answers "did I already add that?" and every well counts.
struct PlateMap: Identifiable, Codable, Equatable, Sendable {
    struct Sample: Identifiable, Codable, Equatable, Sendable {
        var id = UUID()
        var name: String
    }

    /// One tap at the bench. What is filled is worked out from the taps, so undo takes away the last
    /// one, also after the app was closed.
    struct Mark: Codable, Equatable, Sendable {
        let well: Well
        let isIn: Bool
    }

    enum Problem: Error, Equatable {
        /// These wells already have something in them, so what they hold cannot be changed on paper.
        case alreadyFilled([Well])
        case doesNotFit(needed: Int, free: Int)
        /// Every sample has its wells.
        case nothingToPlace
    }

    let id: UUID
    var name = ""
    private(set) var shape: GridShape
    private(set) var samples: [Sample] = []
    private(set) var painted: [Well: Sample.ID] = [:]
    private(set) var marks: [Mark] = []
    var direction = FillDirection.acrossRows
    /// All wells of one sample before the next, to keep the same tip.
    var isBySample = false
    /// What goes into every well, if the person wrote it down. Nil in plates saved before there was one.
    var volume: Volume?

    init(id: UUID = UUID(), shape: GridShape) {
        self.id = id
        self.shape = shape
    }

    // MARK: Looking

    /// The number people see for a sample, counted from 1. It is on the plate where a name won't fit.
    func number(of sample: Sample.ID) -> Int? { samples.firstIndex { $0.id == sample }.map { $0 + 1 } }

    func sample(in well: Well) -> Sample? {
        painted[well].flatMap { id in samples.first { $0.id == id } }
    }

    /// The wells to fill, in order: the painted ones, or all of them if none is.
    var plan: [Well] {
        let wells = shape.wells(direction)
        guard !painted.isEmpty else { return wells }
        let mine = wells.filter { painted[$0] != nil }
        guard isBySample else { return mine }
        let order = Dictionary(uniqueKeysWithValues: samples.enumerated().map { ($1.id, $0) })
        func place(_ well: Well) -> Int { painted[well].flatMap { order[$0] } ?? samples.count }
        // `sorted` may mix up wells of the same sample, so their old order decides between them.
        return mine.enumerated().sorted { (place($0.element), $0.offset) < (place($1.element), $1.offset) }.map(\.element)
    }

    var filled: Set<Well> {
        marks.reduce(into: []) { wells, mark in
            if mark.isIn { wells.insert(mark.well) } else { wells.remove(mark.well) }
        }
    }

    /// The first one still empty, so a well that was passed over comes up again.
    var next: Well? {
        let filled = filled
        return plan.first { !filled.contains($0) }
    }

    var isDone: Bool { next == nil }

    /// Something is in it, and there are wells left to fill.
    var isHalfFull: Bool { !isDone && !filled.isDisjoint(with: plan) }

    // MARK: Filling

    /// Marks a well as filled, or takes the mark away. False for a well that is not on the map.
    @discardableResult mutating func toggle(_ well: Well) -> Bool {
        guard plan.contains(well) else { return false }
        marks.append(Mark(well: well, isIn: !filled.contains(well)))
        return true
    }

    /// Takes back the last tap and says which well it was.
    @discardableResult mutating func undo() -> Well? { marks.popLast()?.well }

    /// The same plate again, for the next reagent.
    mutating func clearMarks() { marks = [] }

    // MARK: Samples

    /// One name, or several pasted at once with commas or on their own lines.
    @discardableResult mutating func addSamples(_ text: String) -> [Sample] {
        let names = text.split(whereSeparator: { ",;\t".contains($0) || $0.isNewline }).compactMap { String($0).nilIfBlank }
        let new = names.map { Sample(name: $0) }
        samples += new
        return new
    }

    /// One name as it is, also with a comma in it. Nil if it is blank.
    mutating func addSample(_ name: String) -> Sample.ID? {
        guard let name = name.nilIfBlank else { return nil }
        let new = Sample(name: name)
        samples.append(new)
        return new.id
    }

    mutating func rename(_ sample: Sample.ID, to name: String) {
        guard let name = name.nilIfBlank, let index = samples.firstIndex(where: { $0.id == sample }) else { return }
        samples[index].name = name
    }

    mutating func remove(_ sample: Sample.ID) throws {
        try checkEmpty(painted.filter { $0.value == sample }.map(\.key))
        painted = painted.filter { $0.value != sample }
        samples.removeAll { $0.id == sample }
    }

    // MARK: Painting

    /// Puts a sample in these wells, or clears them for nil. All or none, so half a row never changes.
    mutating func paint(_ wells: [Well], with sample: Sample.ID?) throws {
        let changed = wells.filter { shape.contains($0) && painted[$0] != sample }
        try checkEmpty(changed)
        for well in changed { painted[well] = sample }
    }

    /// Gives every sample that has no wells yet the next free ones, in filling order.
    mutating func layOut(copies: Int) throws {
        let placed = Set(painted.values)
        let waiting = samples.filter { !placed.contains($0.id) }
        guard !waiting.isEmpty, copies > 0 else { throw Problem.nothingToPlace }
        let filled = filled
        let free = shape.wells(direction).filter { painted[$0] == nil && !filled.contains($0) }
        let (needed, isTooMany) = waiting.count.multipliedReportingOverflow(by: copies)
        guard !isTooMany, needed <= free.count else { throw Problem.doesNotFit(needed: isTooMany ? .max : needed, free: free.count) }
        for (index, well) in free.prefix(needed).enumerated() { painted[well] = waiting[index / copies].id }
    }

    /// Refuses if a well in use would fall off the edge.
    mutating func resize(to new: GridShape) throws {
        let lost = Set(painted.keys).union(filled).filter { !new.contains($0) }
        guard lost.isEmpty else { throw Problem.alreadyFilled(Self.inOrder(lost)) }
        // An undone tap could still point outside.
        marks.removeAll { !new.contains($0.well) }
        shape = new
    }

    private func checkEmpty(_ wells: [Well]) throws {
        let taken = filled.intersection(wells)
        guard taken.isEmpty else { throw Problem.alreadyFilled(Self.inOrder(taken)) }
    }

    private static func inOrder(_ wells: Set<Well>) -> [Well] { wells.sorted { ($0.row, $0.column) < ($1.row, $1.column) } }

    // MARK: The record

    /// Once every well on the map is filled: how many, and what is in which.
    var record: CalculationRecord? {
        guard isDone, !plan.isEmpty else { return nil }
        let count = RecordedItem(.wellsFilled, .count(plan.count))
        let contents = samples.compactMap { sample -> RecordedItem? in
            let wells = painted.filter { $0.value == sample.id }.map(\.key)
            return wells.isEmpty ? nil : RecordedItem(.wells, .text(WellRanges.text(wells)), name: sample.name)
        }
        let label = name.nilIfBlank.map { [RecordedItem(.label, .text($0))] } ?? []
        let each = volume.map { [RecordedItem(.volumePerWell, $0)] } ?? []
        return CalculationRecord(
            kind: .plateMap,
            inputs: label + [RecordedItem(.rows, .count(shape.rows)), RecordedItem(.columns, .count(shape.columns))] + each,
            formula: "", results: [count] + contents, warnings: [])
    }
}

/// "A1 to A12, C3" in place of thirteen names.
enum WellRanges {
    static func text(_ wells: [Well]) -> String {
        // Along the rows or down the columns, whichever is shorter to read.
        let across = runs(wells, line: \.row, step: \.column)
        let down = runs(wells, line: \.column, step: \.row)
        return (down.count < across.count ? down : across).joined(separator: ", ")
    }

    private static func runs(_ wells: [Well], line: (Well) -> Int, step: (Well) -> Int) -> [String] {
        var runs: [[Well]] = []
        for well in Set(wells).sorted(by: { (line($0), step($0)) < (line($1), step($1)) }) {
            if let last = runs.last?.last, line(last) == line(well), step(last) + 1 == step(well) {
                runs[runs.count - 1].append(well)
            } else {
                runs.append([well])
            }
        }
        return runs.flatMap { run -> [String] in
            guard run.count > 2, let first = run.first, let last = run.last else { return run.map(\.name) }
            return ["\(first.name) to \(last.name)"]
        }
    }
}
