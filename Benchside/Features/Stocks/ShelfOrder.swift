import Foundation
import Lexicon

enum ShelfOrder: String, CaseIterable, Sendable {
    case name, newest
}

extension [Stock] {
    /// By name, so two of the same sit next to each other, then by strength on the label, then the
    /// newest first. Capitals do not count, or "kan" would come before "Kan" whatever their
    /// strengths.
    var onShelf: [Stock] { sorted { $0.comes(before: $1, .orderedSame) } }

    func onShelf(by order: ShelfOrder) -> [Stock] {
        switch order {
        case .name: onShelf
        case .newest: sorted { $0.comes(before: $1, $0.isNewer(than: $1)) }
        }
    }
}

private extension Stock {
    /// A bottle with no date goes last. Nothing is assumed about its age.
    func isNewer(than other: Stock) -> ComparisonResult {
        switch (made, other.made) {
        case (let a?, let b?): a == b ? .orderedSame : a > b ? .orderedAscending : .orderedDescending
        case (nil, nil): .orderedSame
        case (_, nil): .orderedAscending
        case (nil, _): .orderedDescending
        }
    }

    /// `first` decides if it can. After that come name, strength, date and note.
    func comes(before other: Stock, _ first: ComparisonResult) -> Bool {
        let text = StockText()
        let steps = [
            first,
            name.lowercased().localizedStandardCompare(other.name.lowercased()),
            text.concentration(concentration).localizedStandardCompare(text.concentration(other.concentration)),
            isNewer(than: other),
            (note ?? "").localizedStandardCompare(other.note ?? ""),
        ]
        return steps.first { $0 != .orderedSame } == .orderedAscending
    }
}

extension LabLexicon {
    func twins(of stock: Stock, in stocks: [Stock]) -> Int {
        stocks.filter { isSameName($0.name, stock.name) }.count
    }
}
