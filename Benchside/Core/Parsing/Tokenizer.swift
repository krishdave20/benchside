/// One piece of a transcript: a word, a number, a ratio or a symbol.
struct Token: Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        case word
        case number(Double)
        /// "1:4", and also a clock time such as "9:30".
        case ratio(Double, Double)
        case symbol
    }

    let text: String
    let kind: Kind
    /// Lower case, with plain apostrophes. Case is kept in `text`, since mM and mm differ.
    let word: String
    /// Where it sits in the original text, so a note can keep its exact wording.
    let range: Range<String.Index>
    /// True after a comma or a full stop, which separates two numbers.
    let followsBreak: Bool

    var isNumber: Bool { if case .number = kind { true } else { false } }
}

enum Tokenizer {
    static func tokens(in text: String) -> [Token] {
        var tokens: [Token] = []
        var followsBreak = false
        var index = text.startIndex

        func add(_ end: String.Index, _ kind: Token.Kind) {
            let piece = String(text[index..<end])
            let word = piece.lowercased().replacing("’", with: "'")
            tokens.append(
                Token(text: piece, kind: kind, word: word, range: index..<end, followsBreak: followsBreak))
            followsBreak = false
            index = end
        }

        while index < text.endIndex {
            let rest = text[index...]
            let previous = index == text.startIndex ? nil : text[text.index(before: index)]
            if let (end, kind) = number(rest, after: previous) {
                add(end, kind)
            } else if isWordCharacter(text[index]) {
                addWords(rest, add: add)
            } else if "/%^×".contains(text[index]) || isMinus(text[index]) && text[index] != "-" {
                add(text.index(after: index), .symbol)
            } else {
                if ",.;:?!".contains(text[index]) { followsBreak = true }
                index = text.index(after: index)
            }
        }
        return tokens
    }

    private static func isWordCharacter(_ c: Character) -> Bool {
        c.isLetter || c.isNumber || c == "°" || c == "\u{00B5}" || c == "'" || c == "’"
    }

    private static func isMinus(_ c: Character) -> Bool { c == "-" || c == "−" }

    private static func isDigit(_ c: Character) -> Bool { c.isASCII && c.isNumber }

    /// Adds one word, or two for "threefold" and "xTAE", which mean "three fold" and "x TAE".
    private static func addWords(_ rest: Substring, add: (String.Index, Token.Kind) -> Void) {
        let end = rest.firstIndex { !isWordCharacter($0) } ?? rest.endIndex
        let word = rest[..<end].lowercased()
        if word.hasSuffix("fold"), NumberReader.isNumberWord(String(word.dropLast(4))) {
            add(rest.index(end, offsetBy: -4), .word)
        }
        // Recognizers run a short name into the X before it: "one x TAE" comes back
        // as "1 XTAE", and "5000 x g" as "5000 XG".
        if word == "xg" || word.count > 3 && word.hasPrefix("x") && joinedToX.contains(String(word.dropFirst())) {
            add(rest.index(after: rest.startIndex), .word)
        }
        add(end, .word)
    }

    private static let joinedToX: Set = ["tae", "tbe", "tbs", "pbs", "amp", "kan", "carb", "spec", "chlor", "tet"]

    /// Reads "13,000", "95.5", ".5", "-80", "1e5" or "1:4" from the start of `text`.
    private static func number(
        _ text: Substring, after previous: Character?
    ) -> (String.Index, Token.Kind)? {
        var index = text.startIndex
        var digits = ""
        if let first = text.first, isMinus(first) {
            // A hyphen after a letter or digit joins words. It is not a minus sign.
            guard previous.map({ !isWordCharacter($0) }) ?? true else { return nil }
            digits = "-"
            index = text.index(after: index)
        }
        func character(_ offset: Int) -> Character? {
            text.index(index, offsetBy: offset, limitedBy: text.endIndex)
                .flatMap { $0 < text.endIndex ? text[$0] : nil }
        }
        func takeDigits() {
            while let c = character(0) {
                if isDigit(c) {
                    digits.append(c)
                } else if c != "," || !(1...3).allSatisfy({ character($0).map(isDigit) ?? false })
                    || character(4).map(isDigit) ?? false
                {
                    return
                }
                index = text.index(after: index)
            }
        }
        let startsWithPoint = character(0) == "." && character(1).map(isDigit) ?? false
        guard startsWithPoint || character(0).map(isDigit) ?? false else { return nil }
        takeDigits()
        // Recognizers write "three hundred" as "3 00" and "one thousand" as "1 000". Nobody says
        // "00" as a number of its own, so the two always belong together.
        while !digits.contains("."), character(0) == " ", let zeros = [3, 2].first(where: { count in
            (1...count).allSatisfy { character($0) == "0" } && !(character(count + 1).map(isWordCharacter) ?? false)
        }) {
            digits += String(repeating: "0", count: zeros)
            index = text.index(index, offsetBy: zeros + 1)
        }
        if character(0) == ".", character(1).map(isDigit) ?? false {
            digits += digits.last.map(isDigit) ?? false ? "." : "0."
            index = text.index(after: index)
            takeDigits()
        }
        if let e = character(0), e == "e" || e == "E" {
            let signed = character(1).map { isMinus($0) || $0 == "+" } ?? false
            if character(signed ? 2 : 1).map(isDigit) ?? false {
                digits += signed && character(1) != "+" ? "e-" : "e"
                index = text.index(index, offsetBy: signed ? 2 : 1)
                takeDigits()
            }
        }
        guard let value = Double(digits) else { return nil }
        if character(0) == ":", character(1).map(isDigit) ?? false {
            digits = ""
            index = text.index(after: index)
            takeDigits()
            if let second = Double(digits) { return (index, .ratio(value, second)) }
        }
        return (index, .number(value))
    }
}
