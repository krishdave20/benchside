import Lexicon

/// What the shelf has under a name. `which` means the person has to choose. Nothing in the app
/// may choose for them, because two bottles can differ tenfold.
enum StockMatch: Hashable, Sendable {
    case none
    case one(Stock)
    case which([Stock])

    init(_ stocks: [Stock]) {
        self = switch stocks.count {
        case 0: .none
        case 1: .one(stocks[0])
        default: .which(stocks)
        }
    }
}

/// Finds saved bottles by reagent. Calculators use it now, and voice can use it later.
protocol StockLookup: Sendable {
    func bottles(of reagent: String) -> StockMatch
}

/// "Kan", "kan" and "kanamycin" are one reagent. "Kanamycin plasmid prep" is not, so only the
/// whole name counts.
struct StockFinder: StockLookup {
    let stocks: [Stock]
    let lexicon: LabLexicon

    func bottles(of reagent: String) -> StockMatch {
        StockMatch(stocks.filter { lexicon.isSameName($0.name, reagent) })
    }
}
