import Foundation

extension PastePlan {
    /// A line under another one is inside it. In a table, the column for it says so.
    static func locations(_ sheet: PasteSheet, _ places: inout PastePlaces) -> [Item] {
        var maker = PastedLocations(sheet: sheet, places: places)
        for row in sheet.table.rows { maker.make(row) }
        places = maker.places
        return sheet.table.rows.compactMap { maker.items[$0.id] }
    }
}

/// Makes the locations one by one. A row can be inside one that comes further down, so each asks for
/// the one it is in first.
private struct PastedLocations {
    let sheet: PasteSheet
    var places: PastePlaces
    var items: [Int: PastePlan.Item] = [:]
    /// The location each row stands for, which may be one that was saved before.
    private var ids: [Int: UUID] = [:]
    private var open: Set<Int> = []
    private let parents: [Int: PastedTable.Row]

    init(sheet: PasteSheet, places: PastePlaces) {
        self.sheet = sheet
        self.places = places
        var parents: [Int: PastedTable.Row] = [:]
        var path: [PastedTable.Row] = []
        var heading: PastedTable.Row?
        for row in sheet.table.rows where !sheet.table.isTable {
            if row.isHeading { (heading, path) = (row, []); continue }
            path = Array(path.prefix(row.depth))
            parents[row.id] = path.last ?? heading
            path.append(row)
        }
        self.parents = parents
    }

    mutating func make(_ row: PastedTable.Row) {
        guard items[row.id] == nil, open.insert(row.id).inserted else { return }
        defer { open.remove(row.id) }
        let name = sheet.line(row, .name)
        var item = PastePlan.Item(id: row.id, name: name ?? "", leftOut: sheet.leftOut(row))
        guard let name else {
            item.need = .name
            item.isSkipped = sheet.skips[row.id] ?? false
            items[row.id] = item
            return
        }
        if sheet.skips[row.id] == true {
            item.isSkipped = true
            item.thing = .location(Location(name: name))
            items[row.id] = item
            // What is saved under this name can still hold the others.
            if case .one(let id) = places.find(name) { ids[row.id] = id }
            return
        }
        var inside: UUID?
        let outer = sheet.line(row, .inside)
        if let parent = parents[row.id] {
            make(parent)
            inside = ids[parent.id]
        } else if let outer {
            inside = self.inside(outer, of: row, &item)
        }
        var location = Location(name: name, inside: inside)
        readKind(row, &location, &item)
        let same = places.list.named(name)
        // Without a word about where it is, one with this name anywhere is most likely the same.
        let twin = same.first { $0.inside == inside } ?? (inside == nil && outer == nil && same.count == 1 ? same.first : nil)
        if let twin {
            let isPasted = ids.values.contains(twin.id)
            (item.canAdd, item.isSkipped) = (false, true)
            item.notices = [isPasted ? .repeated : .saved]
            location = twin
        } else {
            places.add(location)
        }
        ids[row.id] = location.id
        item.thing = .location(location)
        items[row.id] = item
    }

    private mutating func inside(_ outer: String, of row: PastedTable.Row, _ item: inout PastePlan.Item) -> UUID? {
        // Another row may be the one it is in. A row that is being made right now would be a loop.
        let rows = sheet.table.rows.filter { other in
            other.id != row.id && !open.contains(other.id) && sheet.skips[other.id] != true
                && sheet.line(other, .name).map { Location.isSameName($0, outer) } ?? false
        }
        if rows.count == 1 {
            make(rows[0])
            if let id = ids[rows[0].id] { return id }
        }
        if rows.count < 2, let id = places.findOrMake(outer) { return id }
        item.notices.append(rows.count > 1 || places.find(outer) == .several ? .severalPlaces(outer) : .noPlace(outer))
        return nil
    }

    /// Only words that say one thing. "12 x 8" could be either way round, so it is left to the person.
    private func readKind(_ row: PastedTable.Row, _ location: inout Location, _ item: inout PastePlan.Item) {
        if let text = sheet.line(row, .kind) {
            let word = text.lowercased()
            location.kind = LocationKind(rawValue: word) ?? ["drawer": .shelf, "refrigerator": .fridge][word]
            if location.kind == nil { item.notices.append(.kind(text)) }
        }
        guard let text = sheet.line(row, .size) else { return }
        if location.kind?.hasSpots == true, let match = text.wholeMatch(of: /(\d{1,2})\s*[xX\u{00D7}]\s*(\d{1,2})/), match.1 == match.2,
            let grid = GridShape(text: "\(match.1)x\(match.2)") {
            location.grid = grid
        } else {
            item.notices.append(.size(text))
        }
    }
}
