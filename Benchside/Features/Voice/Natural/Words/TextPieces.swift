import Foundation

/// One piece of a line: a number, a run of letters, or a symbol.
struct TextPiece: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        /// The digits before and after the decimal point. `part` is nil for a whole number.
        case number(whole: String, part: String?)
        case letters
        case symbol
        /// "⁸" in 10⁸, as ordinary digits.
        case raised(String)
    }

    let kind: Kind
    /// As written, apart from odd forms of the same letter.
    let text: String
    /// False if it touches the piece before it, as in "BL21".
    let isSpaced: Bool
}

/// Cuts a line into pieces. Every character ends up in a piece, except spaces and the invisible
/// marks that only change how the character before them is drawn.
struct TextCutter {
    /// The character before the decimals, "." or ",". The app writes numbers the way the phone does.
    var decimalMark: Character = "."

    func pieces(of text: String) -> [TextPiece] {
        let characters = Array(Self.plain(text))
        var pieces: [TextPiece] = []
        var place = 0
        var isSpaced = true
        func character(_ index: Int) -> Character? { characters.indices.contains(index) ? characters[index] : nil }
        func digits(from start: Int) -> String {
            String(characters[min(start, characters.count)...].prefix { $0.isASCII && $0.isNumber })
        }

        while let next = character(place) {
            let start = place
            var kind = TextPiece.Kind.symbol
            if next.isNewline {
                // A new line is a pause, as after a full stop.
                if let last = pieces.last, !".,:;!?".contains(last.text) {
                    pieces.append(TextPiece(kind: .symbol, text: ".", isSpaced: false))
                }
                isSpaced = true
                place += 1
                continue
            } else if next.isWhitespace {
                isSpaced = true
                place += 1
                continue
            } else if next.isASCII, next.isNumber {
                var whole = digits(from: place)
                place += whole.count
                let grouping: Character = decimalMark == "." ? "," : "."
                // "1,500", but not "1,2,3" and not "wells 1,200".
                while whole.count <= 3 || place > start + 3, whole != "0", character(place) == grouping,
                    digits(from: place + 1).count == 3 {
                    whole += digits(from: place + 1)
                    place += 4
                }
                var part: String?
                if let mark = character(place), mark == "." || mark == decimalMark {
                    let after = digits(from: place + 1)
                    // "1.2.3" is a version, not a decimal number.
                    let isVersion = character(place + 1 + after.count) == mark && !digits(from: place + 2 + after.count).isEmpty
                    let isInVersion = pieces.last?.text == "." && !isSpaced
                    if !after.isEmpty, !isVersion, !isInVersion {
                        part = after
                        place += 1 + after.count
                    }
                }
                kind = .number(whole: whole, part: part)
            } else if Self.isLetter(next) {
                while let letter = character(place),
                    Self.isLetter(letter) || (letter == "'" && character(place + 1).map(Self.isLetter) == true) { place += 1 }
                kind = .letters
            } else if Self.raised[next] != nil {
                while let mark = character(place), Self.raised[mark] != nil { place += 1 }
                kind = .raised(String(characters[start..<place].compactMap { Self.raised[$0] }))
            } else {
                place += 1
            }
            pieces.append(TextPiece(kind: kind, text: String(characters[start..<place]), isSpaced: isSpaced))
            isSpaced = false
        }
        return pieces
    }

    /// "α" and "µ" have names of their own, so they count as symbols.
    private static func isLetter(_ character: Character) -> Bool {
        character.isLetter && SpokenSymbols.names[character] == nil
    }

    private static let raised: [Character: Character] = [
        "⁰": "0", "¹": "1", "²": "2", "³": "3", "⁴": "4", "⁵": "5", "⁶": "6", "⁷": "7", "⁸": "8", "⁹": "9", "⁻": "-", "⁺": "+",
    ]

    // MARK: Odd characters

    private static let same: [Character: String] = [
        "\u{2018}": "'", "\u{2019}": "'", "\u{02BC}": "'", "\u{2032}": "'", "\u{2033}": "\"", "\u{2212}": "-", "\u{2010}": "-",
        "\u{2011}": "-", "\u{03BC}": "µ", "\u{2126}": "Ω", "\u{2044}": "/", "\u{2215}": "/", "½": " 1/2", "¼": " 1/4",
        "¾": " 3/4",
        "₀": "0", "₁": "1", "₂": "2", "₃": "3", "₄": "4", "₅": "5", "₆": "6", "₇": "7", "₈": "8", "₉": "9",
    ]

    /// Accents go, other alphabets are written in Latin letters, and digits become 0 to 9.
    private static func plain(_ text: String) -> String {
        var result = ""
        for character in text {
            if character.isASCII || raised[character] != nil || SpokenSymbols.isKnown(character) {
                result.append(character == "\r\n" ? "\n" : character)
            } else if let same = same[character] {
                result += same
            } else if let digit = character.wholeNumberValue, (0...9).contains(digit) {
                result += String(digit)
            } else if character.isLetter {
                let latin = String(character).applyingTransform(.toLatin, reverse: false)?
                    .applyingTransform(.init("Latin-ASCII"), reverse: false) ?? ""
                let letters = latin.filter { $0.isASCII && $0.isLetter }
                result += letters.isEmpty ? String(character) : letters
            } else if character.isWhitespace {
                result.append(character.isNewline ? "\n" : " ")
            } else if !character.unicodeScalars.allSatisfy(isInvisible) {
                result.append(character)
            }
        }
        return result
    }

    private static func isInvisible(_ scalar: Unicode.Scalar) -> Bool {
        let hidden: [Unicode.GeneralCategory] = [.control, .format, .nonspacingMark, .enclosingMark, .surrogate, .privateUse, .unassigned]
        return hidden.contains(scalar.properties.generalCategory)
    }
}

/// How symbols are said.
enum SpokenSymbols {
    static let names: [Character: String] = [
        "%": "percent", "&": "and", "+": "plus", "=": "equals", "×": "times", "/": "slash", "°": "degrees",
        "±": "plus or minus",
        "~": "about", "≈": "about", "<": "less than", ">": "more than", "≤": "at most", "≥": "at least", "#": "number",
        "@": "at",
        "→": "to", "÷": "divided by", "µ": "micro", "$": "dollars", "€": "euros", "£": "pounds", "·": "dot", "•": "",
        "*": "star",
        "^": "to the", "_": "", "-": "", "–": "", "|": "", "\\": "backslash", "`": "", "'": "", "™": "", "®": "", "©": "",
        "α": "alpha", "β": "beta", "γ": "gamma", "δ": "delta", "Δ": "delta", "ε": "epsilon", "κ": "kappa", "λ": "lambda",
        "π": "pi",
        "σ": "sigma", "τ": "tau", "φ": "phi", "ψ": "psi", "ω": "omega", "Ω": "ohms", "θ": "theta", "ρ": "rho", "χ": "kai",
        "∞": "infinity", "√": "root", "≠": "is not",
    ]
    static let marks: Set<Character> = [",", ".", "!", "?", ";", ":", "…", "—", "\"", "“", "”", "(", ")", "[", "]", "{", "}"]

    static func isKnown(_ character: Character) -> Bool { names[character] != nil || marks.contains(character) }

    /// "🔬" is "microscope", from the name that Unicode gives it.
    static func unicodeName(_ character: Character) -> String {
        let name = character.unicodeScalars.first?.properties.name?.lowercased() ?? ""
        let words = name.split { !$0.isLetter || !$0.isASCII }.filter { $0.count > 1 }.prefix(4).map(String.init)
        return words.isEmpty ? "symbol" : words.joined(separator: " ")
    }
}
