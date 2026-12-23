import Foundation
import Lexicon

/// Searches everything saved, with plain rules.
struct KeptFinder: Sendable {
    let stocks: [Stock]
    let places: LocationList
    let lexicon: LabLexicon

    func find(_ query: KeptQuery) -> KeptAnswer {
        guard let words = query.location else { return .found(things(query, in: nil)) }
        let matches = places.matching(words)
        switch matches.count {
        case 0: return .noSuchLocation(words)
        case 1: return .found(things(query, in: matches[0].id))
        default: return .whichLocation(matches)
        }
    }

    /// The same search once the person has said which location they meant.
    func things(_ query: KeptQuery, in location: UUID?) -> [KeptThing] {
        var found: [KeptThing] = []
        if query.kinds.contains(.stock) {
            var bottles = query.name.map(self.bottles(named:)) ?? stocks
            if let location { bottles = bottles.filter { places.contains($0.location, in: location) } }
            if let days = query.made { bottles = bottles.filter { $0.made.map(days.contains) ?? false } }
            found += sorted(bottles).map(KeptThing.stock)
        }
        // A location has no date, so it cannot answer a question about when.
        if query.kinds.contains(.location), query.made == nil {
            var some = query.name.map(places.matching) ?? places.outline.map(\.location)
            if let location { some = some.filter { $0.id != location && places.contains($0.id, in: location) } }
            found += some.map(KeptThing.location)
        }
        return found
    }

    /// Bottles of that reagent under any of its names. Only if there are none, bottles that have
    /// all the words in their name, so "loading dye" finds "6X loading dye". Good enough to show
    /// someone, and never used to fill in a concentration. `StockLookup` does that.
    func bottles(named name: String) -> [Stock] {
        let same = stocks.filter { lexicon.isSameName($0.name, name) }
        guard same.isEmpty else { return same }
        let wanted = Self.words(name)
        guard !wanted.isEmpty else { return [] }
        return stocks.filter { wanted.isSubset(of: Self.words($0.name)) }
    }

    private static func words(_ text: String) -> Set<String> {
        Set(text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init))
            .subtracting(["my", "the", "a", "an", "of", "bottle", "bottles", "stock"])
    }

    /// Newest first, then by name. Bottles with no date go last.
    private func sorted(_ bottles: [Stock]) -> [Stock] {
        bottles.sorted { a, b in
            if a.made != b.made {
                guard let one = a.made else { return false }
                return b.made.map { one > $0 } ?? true
            }
            return a.name.lowercased().localizedStandardCompare(b.name.lowercased()) == .orderedAscending
        }
    }
}
