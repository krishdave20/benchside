import Foundation
import Lexicon

/// Finds the saved bottles of what a protocol lists. It compares names the way `StockFinder` does,
/// and is stricter about it: whoever talks can say which Tris they mean, and a list cannot. When it
/// is in doubt there is no match.
struct MaterialMatcher: Sendable {
    let stocks: [Stock]
    let lexicon: LabLexicon
    private let names: [StatedName]

    init(stocks: [Stock], lexicon: LabLexicon) {
        self.stocks = stocks
        self.lexicon = lexicon
        names = stocks.map { StatedName($0.name) }
    }

    func bottles(for material: Material) -> [Stock] {
        let wanted = StatedName(material.name)
        let strengths = wanted.strengths + [material.concentration.flatMap(StatedStrength.init)].compactMap(\.self)
        // Only read if the material itself says nothing.
        let noted = strengths.isEmpty ? StatedName.strengths(in: material.notes) : []
        return zip(stocks, names).filter { stock, name in
            isSame(name, wanted) && fits(stock, name, strengths, noted: noted)
        }.map(\.0)
    }

    // MARK: Names

    /// These set two forms of one thing apart, or a powder from a plate.
    private static let forms: Set = [
        "base", "hcl", "hydrochloride", "trizma", "edta", "plate", "plates", "agar", "acid", "free", "salt", "disodium", "anhydrous",
        "monohydrate", "dihydrate", "heptahydrate", "hexahydrate", "kit",
    ]

    private func isSame(_ a: StatedName, _ b: StatedName) -> Bool {
        guard lexicon.isSameName(a.name, b.name), a.signs == b.signs else { return false }
        // Written the same but for spaces and signs. "Buffer 1.5" and "Buffer 15" are too.
        if Self.plain(a.name) == Self.plain(b.name) { return Self.numbers(a.name) == Self.numbers(b.name) }
        // Two names for one thing. The vocabulary has "Tris base" and "Tris HCl" down as Tris.
        return Self.formWords(a.name) == Self.formWords(b.name)
    }

    private static func plain(_ name: String) -> String { name.lowercased().filter { $0.isLetter || $0.isNumber } }

    private static func numbers(_ name: String) -> [Substring] {
        name.split { !$0.isNumber && $0 != "." && $0 != "," }.filter { $0.contains(where: \.isNumber) }
            .map { $0.last?.isNumber == true ? $0 : $0.dropLast() }
    }

    private static func formWords(_ name: String) -> Set<String> {
        Set(name.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)).intersection(forms)
    }

    // MARK: Strengths

    /// A bottle that gives no strength never answers for a material that asks for one.
    private func fits(_ stock: Stock, _ name: StatedName, _ wanted: [StatedStrength], noted: [StatedStrength]) -> Bool {
        let label = stock.concentration.flatMap { StatedStrength($0.value) }
        let own = name.strengths + [label].compactMap(\.self)
        if wanted.isEmpty {
            // Notes are full of other numbers. They only count against a bottle of another strength.
            let comparable = noted.filter { note in own.contains { $0.kind == note.kind } }
            return comparable.isEmpty || comparable.contains { note in own.contains { $0.agrees(with: note) } }
        }
        return wanted.allSatisfy { one in own.contains { $0.agrees(with: one) } }
            && own.allSatisfy { one in wanted.contains { $0.agrees(with: one) } }
    }
}
