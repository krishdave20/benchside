import Foundation

extension PastePlan {
    // MARK: Kits

    /// Lines under a kit, or rows with its name again or none, are what is in it.
    static func kits(_ sheet: PasteSheet, _ shelf: PasteShelf, _ places: inout PastePlaces) -> [Item] {
        var used = shelf.filled
        var groups: [(name: String?, rows: [PastedTable.Row])] = []
        let hasHeadings = sheet.table.rows.contains(where: \.isHeading)
        for row in sheet.table.rows {
            let name = sheet.line(row, .name)
            let isInside: Bool =
                if sheet.table.isTable {
                    sheet.column(.contents) != nil && (name == nil || groups.last?.name.map { same($0, name ?? "") } ?? false)
                } else {
                    !row.isHeading && (row.depth > 0 || hasHeadings)
                }
            if isInside, !groups.isEmpty { groups[groups.count - 1].rows.append(row) } else { groups.append((name, [row])) }
        }
        var kept: [ReagentKit] = []
        return groups.map { group in
            let first = group.rows[0]
            var item = Item(id: first.id, name: group.name ?? "")
            var kit = ReagentKit(name: group.name ?? "")
            var contents: [String] = []
            var notes: [String] = []
            // Read first, because a skipped kit must not make a location.
            if sheet.skips[first.id] != true {
                let (place, placeNotes, placeNotices) = Self.place(sheet, first, shelf, &places, used: used)
                kit.place = place
                notes += placeNotes
                item.notices += placeNotices
            }
            for row in group.rows {
                let expires = day(sheet, row, .expires)
                let opened = day(sheet, row, .opened, last: shelf.today)
                item.notices += [opened.notice, expires.notice].compactMap(\.self)
                var own = sheet.extras(row) + [opened.note, expires.note].compactMap(\.self)
                if row.id != first.id { own += [sheet.labeled(row, .location), sheet.labeled(row, .spot)].compactMap(\.self) }
                if let day = expires.day {
                    // Two dates in one kit belong to its parts, and neither is the kit's.
                    if row.id == first.id || kit.expires == day { kit.expires = day } else { own += [sheet.labeled(row, .expires)].compactMap(\.self) }
                }
                if let day = opened.day, !kit.setup.contains(where: { $0.day == day }) { kit = kit.adding(shelf.opened, on: day) }
                var parts = sheet.text(row, .contents).map(PastedTable.words) ?? []
                if !sheet.table.isTable, row.id != first.id { parts += [sheet.line(row, .name)].compactMap(\.self) }
                if group.rows.count > 1, !parts.isEmpty, !own.isEmpty {
                    parts[parts.count - 1] += " (\(own.joined(separator: "; ")))"
                } else {
                    notes += own
                }
                contents += parts
            }
            kit.contents = contents.isEmpty ? nil : contents
            kit.note = notes.isEmpty ? nil : notes.joined(separator: "; ")
            item.rest = contents + notes
            guard let name = group.name else { item.need = .name; item.isSkipped = sheet.skips[first.id] ?? false; return item }
            item.thing = .kit(kit)
            let isSaved = shelf.kits.contains { $0.isCalled(name) }
            let isRepeated = kept.contains { $0.isCalled(name) }
            if isSaved { item.notices.insert(.similar, at: 0) } else if isRepeated { item.notices.insert(.repeated, at: 0) }
            item.isSkipped = isSkipped(sheet, first.id, usually: isSaved || isRepeated)
            if !item.isSkipped {
                kept.append(kit)
                if kit.spot != nil { used.insert(kit.place) }
            }
            return item
        }
    }

    // MARK: Names and words

    static func low(_ sheet: PasteSheet, _ shelf: PasteShelf) -> [Item] {
        lines(sheet, saved: shelf.low.map(\.name)) { name, notes in
            .low(LowItem(name: name, day: shelf.today, note: notes.isEmpty ? nil : notes.joined(separator: "; ")))
        }
    }

    static func words(_ sheet: PasteSheet, _ shelf: PasteShelf) -> [Item] {
        lines(sheet, saved: shelf.names) { name, notes in .words(notes.isEmpty ? name : "\(name) (\(notes.joined(separator: "; ")))") }
    }

    private static func lines(_ sheet: PasteSheet, saved: [String], _ make: (String, [String]) -> PastedThing) -> [Item] {
        var kept: [String] = []
        return sheet.table.rows.map { row in
            var item = Item(id: row.id, name: sheet.line(row, .name) ?? "")
            guard !item.name.isEmpty else { (item.need, item.rest, item.isSkipped) = (.name, sheet.extras(row), sheet.skips[row.id] ?? false); return item }
            let thing = make(item.name, sheet.extras(row))
            let words = if case .words(let words) = thing { words } else { item.name }
            item.thing = thing
            if saved.contains(where: { same($0, words) }) {
                (item.canAdd, item.notices) = (false, [.saved])
            } else if kept.contains(where: { same($0, words) }) {
                (item.canAdd, item.notices) = (false, [.repeated])
            } else if row.isTicked {
                item.notices = [.ticked]
            }
            item.isSkipped = isSkipped(sheet, row.id, usually: row.isTicked || row.isHeading, canAdd: item.canAdd)
            if !item.isSkipped { kept.append(words) }
            return item
        }
    }

    // MARK: Recipes, mixes and plates

    static func parts(_ sheet: PasteSheet, _ shelf: PasteShelf) -> [Item] {
        sheet.table.rows.map { row in
            let (name, amount, note) = nameAndAmount(sheet, row)
            var item = Item(id: row.id, name: name ?? "", leftOut: sheet.leftOut(row) + [note].compactMap(\.self))
            item.need = name == nil ? .name : need(amount)
            if let name, item.need == nil, case .read(let number, let unit, let rest) = amount {
                item.leftOut += [rest].compactMap(\.self)
                item.thing = .part(name: name, number: number, unit: unit)
                if unit == LabelConcentration.Unit.percentVolumeVolume.rawValue, number > 100 { item.need = .overOneHundredPercent }
                if shelf.names.contains(where: { same($0, name) }) { item.notices = [.similar] }
            }
            item.isSkipped = isSkipped(sheet, row.id, usually: row.isHeading)
            return item
        }
    }

    /// Rows with the same name are one sample in several wells.
    static func samples(_ sheet: PasteSheet, _ shelf: PasteShelf) -> [Item] {
        var items: [Item] = []
        var used = shelf.taken
        for row in sheet.table.rows {
            let name = sheet.line(row, .name) ?? ""
            var item = Item(id: row.id, name: name, leftOut: sheet.leftOut(row))
            let isSaved = shelf.names.contains { same($0, name) }
            item.isSkipped = isSkipped(sheet, row.id, usually: isSaved || row.isHeading)
            var wells: [Well] = []
            for text in (sheet.line(row, .spot) ?? "").split(whereSeparator: { ",;".contains($0) }).compactMap({ String($0).nilIfBlank }) {
                guard let well = PasteSheet.well(text), shelf.grid?.contains(well) == true else { item.notices.append(.noSuchSpot(text)); continue }
                guard !used.contains(well) else { item.notices.append(.spotTaken(well.name)); continue }
                if !wells.contains(well) { wells.append(well) }
            }
            if !item.isSkipped, !name.isEmpty { used.formUnion(wells) }
            guard !name.isEmpty else { item.need = .name; items.append(item); continue }
            if let index = items.firstIndex(where: { same($0.name, name) }), case .sample(let first, let old)? = items[index].thing,
                sheet.column(.spot) != nil {
                items[index].thing = .sample(name: first, wells: old + wells)
                items[index].notices += item.notices.filter { !items[index].notices.contains($0) }
                items[index].leftOut += item.leftOut
                continue
            }
            item.thing = .sample(name: name, wells: wells)
            if isSaved { item.notices.insert(.similar, at: 0) }
            items.append(item)
        }
        return items
    }
}
