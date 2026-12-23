import Foundation

/// What one column of pasted text is.
enum PasteField: String, CaseIterable, Hashable, Sendable {
    case name, amount, unit, location, spot, made, opened, expires, initials, contents, inside, kind, size
    /// Kept word for word, with its title.
    case note
    /// Listed on the check screen and not saved.
    case leftOut
}

/// The lists that text can be pasted into.
enum PasteKind: String, CaseIterable, Hashable, Sendable {
    case stocks, kits, low, locations
    /// What goes into one recipe, and into one reaction of a master mix.
    case ingredients, mix
    case samples
    /// Lists that are only words, such as things to do.
    case words

    /// What a column can be, in the order they claim one.
    var fields: [PasteField] {
        switch self {
        case .stocks: [.name, .amount, .unit, .location, .spot, .made, .expires, .initials, .note]
        case .kits: [.name, .contents, .location, .spot, .opened, .expires, .note]
        case .low, .words: [.name, .note]
        case .locations: [.name, .inside, .kind, .size]
        case .ingredients, .mix: [.name, .amount, .unit]
        case .samples: [.name, .spot]
        }
    }

    var hasNote: Bool { fields.contains(.note) }

    /// The units an amount can have here, by their symbols.
    var units: [String] {
        let volumes = [Volume.Unit.microliters, .milliliters].map(\.rawValue)
        return switch self {
        case .stocks: LabelConcentration.Unit.allCases.map(\.rawValue)
        case .ingredients:
            LabelConcentration.Unit.allCases.map(\.rawValue) + volumes
                + [Mass.Unit.micrograms, .milligrams, .grams].map(\.rawValue)
        case .mix: volumes
        default: []
        }
    }

    /// What people call a column, the surest name first. Small letters and digits only.
    private func names(_ field: PasteField) -> [String] {
        switch field {
        case .name:
            let own: [String] =
                switch self {
                case .stocks: ["stock", "stockname", "reagentname", "bottle", "antibiotic", "antibody", "enzyme", "primer", "oligo", "plasmid", "sample", "tube", "label"]
                case .kits: ["kit", "kitname", "kits"]
                case .low: ["whattoorder", "supply", "supplies", "consumable", "consumables"]
                case .locations: ["locationname", "box", "boxname", "location", "locations", "storage", "place", "shelf", "freezer", "fridge"]
                case .ingredients, .mix: ["ingredient", "ingredients", "component", "components"]
                case .samples: ["sample", "samplename", "samples", "sampleid", "id"]
                case .words: ["task", "todo", "question", "questions", "tasks", "text"]
                }
            let any = [
                "name", "item", "items", "itemname", "title", "product", "productname", "reagent", "reagents", "chemical", "compound",
                "solution", "buffer", "material", "materials",
            ]
            return self == .kits ? own + any : ["name"] + own + any
        case .amount:
            switch self {
            case .ingredients:
                return ["finalconcentration", "finalconc", "final", "amount", "concentration", "conc", "quantity", "volume", "vol", "mass", "weight"]
            case .mix:
                return ["volumeperreaction", "volperreaction", "volumeperrxn", "volperrxn", "perreaction", "perrxn", "1x", "1reaction", "1rxn", "volume", "vol", "amount"]
            default: return ["concentration", "conc", "stockconcentration", "stockconc", "strength"]
            }
        case .unit: return ["unit", "units", "concentrationunit", "concunit"]
        case .location:
            return ["location", "storagelocation", "storedin", "keptin", "storage", "place", "where", "box", "rack", "shelf", "drawer", "freezer", "fridge"]
        case .spot: return self == .samples ? ["well", "wells", "position", "spot"] : ["spot", "position", "pos", "boxposition", "slot", "well", "cell"]
        case .made: return ["made", "madeon", "datemade", "prepared", "preparedon", "dateprepared", "preparationdate", "prepdate"]
        case .opened: return ["opened", "openedon", "dateopened", "opendate"]
        case .expires:
            return ["expirydate", "expirationdate", "expires", "expireson", "expiry", "expiration", "expdate", "exp", "useby", "usebydate"]
        case .initials: return ["initials", "madeby", "preparedby"]
        case .contents:
            return ["contents", "content", "whatsinit", "components", "component", "parts", "part", "includes", "items", "item", "reagents", "reagent"]
        case .inside: return ["inside", "isin", "in", "parent", "parentlocation", "storedin", "keptin", "freezer", "fridge", "room", "location"]
        case .kind: return ["kind", "type"]
        case .size: return ["size", "grid", "dimensions", "rowsandcolumns", "layout"]
        case .note: return ["note", "notes", "comment", "comments", "remark", "remarks"]
        case .leftOut: return []
        }
    }

    /// Which field each title stands for. Every field gets one column at most, whatever their order.
    func match(_ titles: [String]) -> [PasteField?] {
        let words = titles.map { PasteTitle($0).words }
        var found: [PasteField?] = titles.map { _ in nil }
        for field in fields {
            let names = names(field)
            let best = words.indices.filter { found[$0] == nil }
                .compactMap { index in names.firstIndex(of: words[index]).map { (index, $0) } }
                .min { $0.1 < $1.1 }
            if let best { found[best.0] = field }
        }
        return found
    }

    /// True if these cells name columns and hold no data. "Name" is enough beside titles the app
    /// has never seen, as long as no cell has a number in it.
    func areTitles(_ cells: [String]) -> Bool {
        let filled = cells.filter { !$0.isBlank }
        // One column on its own. "Freezer" there may well be a freezer.
        if cells.count == 1 { return ["name", "item", "items"].contains(PasteTitle(cells[0]).words) }
        let matched = match(cells)
        if matched.count(where: { $0 != nil }) > 1 { return true }
        return filled.count > 1 && matched.contains(.name) && !filled.contains { $0.contains(where: \.isNumber) }
    }
}

/// The title of a column, such as "Conc. (mg/mL)", with the unit apart from the words.
struct PasteTitle: Hashable, Sendable {
    let words: String
    /// As it is written. Only an amount asks what it means.
    let unit: String?

    init(_ title: String) {
        var rest = title
        var unit: String?
        if let match = title.firstMatch(of: /[(\[]([^)\]]+)[)\]]/) {
            unit = String(match.1).trimmed
            rest.removeSubrange(match.range)
        } else if let last = title.split(whereSeparator: \.isWhitespace).last, last.count < title.trimmed.count,
            last.contains("/") || ["µL", "\u{03BC}L", "uL", "mL", "mM", "µM", "uM", "nM", "M"].contains(String(last)) {
            unit = String(last)
            rest = String(title.trimmed.dropLast(last.count))
        }
        self.unit = unit
        words = rest.lowercased().filter { $0.isLetter || $0.isNumber }
    }
}
