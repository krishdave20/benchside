import Foundation

/// Something the person makes, as they wrote it down. The app ships none of these.
struct Recipe: Identifiable, Codable, Hashable, Sendable {
    enum Amount: Codable, Hashable, Sendable {
        /// What it should be in the finished solution. The volume to add depends on the bottle.
        case concentration(LabelConcentration)
        case volume(Volume)
        case mass(Mass)
    }

    struct Part: Identifiable, Codable, Hashable, Sendable {
        var id = UUID()
        var name: String
        var amount: Amount
    }

    var id = UUID()
    var name: String
    /// How much the volumes and masses above make.
    var volume: Volume
    var parts: [Part]
}

/// A recipe held against the bottles in My stocks. It says what is saved and works out volumes from
/// labels. It cannot know how much is left in a bottle, and it never fills in a concentration.
struct RecipeCheck: Hashable, Sendable {
    /// A bottle that can be used, and how much of it.
    struct Use: Hashable, Sendable {
        let stock: Stock
        /// Worked out from its label. Nil when the recipe gives the amount itself.
        let record: CalculationRecord?
        var volume: Volume? {
            guard case .volume(let volume)? = record?.results.first(where: { $0.field == .stockVolume })?.value else { return nil }
            return volume
        }
    }

    enum Finding: Hashable, Sendable {
        /// At least one bottle works. With several, the person picks.
        case ready([Use])
        /// No bottle of that name is saved.
        case notSaved
        /// There is a bottle, but every one is weaker than the recipe needs.
        case tooWeak([Stock])
        /// The label and the recipe measure different things, such as mg/mL and mM. Turning one into
        /// the other takes a molecular weight, and the app does not guess one.
        case otherUnits([Stock])
        /// There is a bottle, but no label gives a concentration, so there is nothing to work with.
        case noStrength([Stock])
    }

    struct Line: Identifiable, Hashable, Sendable {
        let part: Recipe.Part
        /// The part's volume or mass for the volume being made. A concentration stays as it is.
        let amount: Recipe.Amount
        let finding: Finding
        var id: UUID { part.id }
        var isReady: Bool { if case .ready = finding { true } else { false } }
    }

    let lines: [Line]
    /// The liquids come to more than the volume being made, even with the strongest bottles.
    let isOverfull: Bool

    var missing: [Line] { lines.filter { !$0.isReady } }
    var isReady: Bool { missing.isEmpty && !isOverfull && !lines.isEmpty }

    init(_ recipe: Recipe, making volume: Volume, stocks: [Stock], isSameName: (String, String) -> Bool) {
        let factor = volume / recipe.volume
        lines = recipe.parts.map { part in
            let bottles = stocks.filter { isSameName($0.name, part.name) }
            let amount: Recipe.Amount =
                switch part.amount {
                case .concentration: part.amount
                case .volume(let each): .volume(each * factor)
                case .mass(let each): .mass(each * factor)
                }
            return Line(part: part, amount: amount, finding: Self.finding(amount, bottles, volume))
        }
        let liquids = lines.compactMap { line -> Volume? in
            if case .volume(let volume) = line.amount { return volume }
            guard case .ready(let uses) = line.finding else { return nil }
            return uses.compactMap(\.volume).min()
        }
        isOverfull = liquids.reduce(Volume(0, .liters), +).baseValue > volume.baseValue * (1 + 1e-9)
    }

    private static func finding(_ amount: Recipe.Amount, _ bottles: [Stock], _ volume: Volume) -> Finding {
        guard !bottles.isEmpty else { return .notSaved }
        guard case .concentration(let wanted) = amount else { return .ready(bottles.map { Use(stock: $0, record: nil) }) }
        let pairs = bottles.compactMap { stock in
            stock.concentration.flatMap { ConcentrationPair(stock: $0.value, target: wanted.value) }.map { (stock, $0) }
        }
        let labeled = bottles.filter { $0.concentration != nil }
        guard !labeled.isEmpty else { return .noStrength(bottles) }
        guard !pairs.isEmpty else { return .otherUnits(labeled) }
        // The same C1V1 = C2V2 as the calculator. It throws when the stock is too weak.
        let uses = pairs.compactMap { stock, pair in
            (try? pair.stockVolume(finalVolume: volume, pipetting: .appDefault)).map {
                Use(stock: stock, record: $0.naming(source: stock.name, of: .stockConcentration))
            }
        }
        return uses.isEmpty ? .tooWeak(pairs.map(\.0)) : .ready(uses)
    }
}
