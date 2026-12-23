import Foundation

/// A chemical formula such as "CaCl2·2H2O", read into atoms. Reading either gets every character or
/// fails with the reason. It never fills in what is missing.
struct ChemicalFormula: Hashable, Sendable {
    enum Problem: Error, Hashable, Sendable {
        case empty, tooLong, unmatchedBracket, misplacedNumber, charge
        /// It starts with a small letter. "co" could be Co or CO.
        case needsCapitals
        case unknownSymbol(String)
        case unexpected(String)
        /// IUPAC gives this element no standard atomic weight.
        case noStandardWeight(String)
    }

    /// What it is made of, in the order it was written. Used to draw it and to say it.
    enum Piece: Hashable, Sendable {
        case symbol(String)
        case count(Int)
        case open(Character), close(Character)
        case dot
        /// The number in front of a part, such as the 2 in "·2H2O". It is not a subscript.
        case multiplier(Decimal)
    }

    let pieces: [Piece]
    /// How many of each atom. A half hydrate gives halves, so this is not a whole number.
    let atoms: [String: Decimal]

    private static let longest = 120
    private static let largestCount = 9999

    /// `symbols` are the element symbols that exist.
    init(_ text: String, symbols: Set<String>) throws(Problem) {
        let characters = Array(try Self.tidied(text))
        guard !characters.isEmpty else { throw .empty }
        guard characters.count <= Self.longest else { throw .tooLong }
        if let first = characters.first, first.isLowercase { throw .needsCapitals }

        var pieces: [Piece] = []
        var total: [String: Decimal] = [:]
        /// Atoms read so far at each bracket depth, and the bracket that opened it.
        var levels: [(atoms: [String: Decimal], bracket: Character?)] = [([:], nil)]
        var multiplier: Decimal = 1
        var at = 0

        func digits() -> String {
            var found = ""
            while at < characters.count, Self.isDigit(characters[at]) { found.append(characters[at]); at += 1 }
            return found
        }
        func count() throws(Problem) -> Int {
            let written = digits()
            guard !written.isEmpty else { return 1 }
            guard !written.hasPrefix("0"), let number = Int(written), number <= Self.largestCount else { throw .misplacedNumber }
            pieces.append(.count(number))
            return number
        }
        func add(_ atoms: [String: Decimal], times: Decimal) {
            levels[levels.count - 1].atoms.merge(atoms.mapValues { $0 * times }, uniquingKeysWith: +)
        }
        func finishPart() throws(Problem) {
            guard levels.count == 1 else { throw .unmatchedBracket }
            guard !levels[0].atoms.isEmpty else { throw .misplacedNumber }
            total.merge(levels[0].atoms.mapValues { $0 * multiplier }, uniquingKeysWith: +)
            levels = [([:], nil)]
            multiplier = 1
        }

        while at < characters.count {
            let character = characters[at]
            switch character {
            case "A"..."Z":
                var symbol = String(character)
                at += 1
                while at < characters.count, characters[at].isLowercase { symbol.append(characters[at]); at += 1 }
                guard symbols.contains(symbol) else { throw .unknownSymbol(symbol) }
                pieces.append(.symbol(symbol))
                add([symbol: 1], times: Decimal(try count()))
            case "(", "[":
                pieces.append(.open(character))
                levels.append(([:], character))
                at += 1
            case ")", "]":
                guard levels.count > 1, let inner = levels.popLast(), inner.bracket == (character == ")" ? "(" : "["),
                    !inner.atoms.isEmpty else { throw .unmatchedBracket }
                pieces.append(.close(character))
                at += 1
                add(inner.atoms, times: Decimal(try count()))
            case "·":
                try finishPart()
                pieces.append(.dot)
                at += 1
                var written = digits()
                if !written.isEmpty {
                    // Only here can a point be a decimal, as in "·0.5H2O".
                    if at + 1 < characters.count, characters[at] == "·", Self.isDigit(characters[at + 1]) {
                        at += 1
                        written += "." + digits()
                    }
                    guard let number = Decimal(string: written, locale: Locale(identifier: "en_US_POSIX")),
                        number > 0, number <= Decimal(Self.largestCount),
                        !written.hasPrefix("0") || written.hasPrefix("0.") else { throw .misplacedNumber }
                    multiplier = number
                    pieces.append(.multiplier(number))
                }
            case _ where Self.isDigit(character): throw .misplacedNumber
            case "+", "-", "−", "^", "⁺", "⁻": throw .charge
            default: throw .unexpected(String(character))
            }
        }
        try finishPart()
        self.pieces = pieces
        atoms = total
    }

    /// Small raised or lowered digits become plain ones, and every way to write the dot becomes one.
    private static func tidied(_ text: String) throws(Problem) -> String {
        var out = ""
        for character in text.trimmingCharacters(in: .whitespacesAndNewlines) {
            if let index = subscripts.firstIndex(of: character) {
                out += String(index)
            } else if ".•∙⋅*".contains(character) {
                out.append("·")
            } else {
                out.append(character)
            }
        }
        // Space is fine around the dot and nowhere else: "Na Cl" might be two things.
        out = out.replacing(/\s*·\s*/, with: "·")
        if out.contains("··") || out.hasPrefix("·") || out.hasSuffix("·") { throw .unexpected("·") }
        return out
    }

    private static let subscripts: [Character] = ["₀", "₁", "₂", "₃", "₄", "₅", "₆", "₇", "₈", "₉"]
    private static func isDigit(_ character: Character) -> Bool { ("0"..."9").contains(character) }

    // MARK: Writing it

    /// With plain digits: "CaCl2·2H2O".
    var plain: String { written { String($0) } }

    /// With subscripts: "CaCl₂·2H₂O". They are ordinary characters, so they survive a copy.
    var screen: String {
        written { String($0).compactMap(\.wholeNumberValue).map { String(Self.subscripts[$0]) }.joined() }
    }

    private func written(count: (Int) -> String) -> String {
        pieces.map { piece in
            switch piece {
            case .symbol(let symbol): symbol
            case .count(let number): count(number)
            case .open(let bracket), .close(let bracket): String(bracket)
            case .dot: "·"
            case .multiplier(let number): "\(number)"
            }
        }.joined()
    }

    /// For a voice, letter by letter: "C A C L 2, with 2 H 2 O".
    func spoken(open opening: String, close closing: String, with dot: String) -> String {
        pieces.map { piece in
            switch piece {
            case .symbol(let symbol): symbol.uppercased().map(String.init).joined(separator: " ")
            case .count(let number): String(number)
            case .open: opening
            case .close: closing
            case .dot: dot
            case .multiplier(let number): "\(number)"
            }
        }.joined(separator: " ").replacingOccurrences(of: " \(dot)", with: ", \(dot)")
    }

    /// PBS, FBS and KI are all letters that are elements, and also things on a shelf. A formula with
    /// no digit and only one-letter symbols has to be offered, not stated.
    var mayBeShortName: Bool {
        pieces.count > 1 && pieces.allSatisfy { if case .symbol(let symbol) = $0 { symbol.count == 1 } else { false } }
    }

    /// Many different compounds share a formula with carbon and hydrogen in it, so such a formula
    /// never names one.
    var isOrganic: Bool { atoms["C"] != nil && atoms["H"] != nil }
}
