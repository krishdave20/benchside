/// Reads a line the way a scientist would: "4 °C" as "four degrees Celsius", "HEK293" as "hek two
/// ninety three". It turns text into words. `SpokenWords` turns the words into sounds.
///
/// Numbers are in `LabReader+Numbers.swift`, names and codes in `LabReader+Names.swift`.
struct LabReader {
    let accent: SpokenAccent
    let hand: HandWords
    let units: UnitWords
    /// True for a word that the dictionary has, in any capitals.
    let isKnown: (String) -> Bool

    let pieces: [TextPiece]
    var place = 0
    var items: [SpokenItem] = []
    var guesses: [GuessedWord] = []
    private var isInQuotes = false

    init(
        _ text: String, accent: SpokenAccent, hand: HandWords, units: UnitWords = UnitWords(), decimalMark: Character = ".",
        isKnown: @escaping (String) -> Bool
    ) {
        self.accent = accent
        self.hand = hand
        self.units = units
        self.isKnown = isKnown
        pieces = TextCutter(decimalMark: decimalMark).pieces(of: text)
    }

    mutating func read() -> [SpokenItem] {
        while let piece = piece(place) {
            let start = place
            if !readShortForm() {
                switch piece.kind {
                case .number(let whole, let part): readNumber(whole, part)
                case .letters: readLetters(piece.text)
                case .raised(let digits): readRaised(digits)
                case .symbol: readSymbol(piece)
                }
            }
            // Each reader moves on. This makes sure of it, so that no text can keep it here.
            if place <= start { place = start + 1 }
        }
        return Self.joiningLetters(items)
    }

    // MARK: Looking around

    func piece(_ index: Int) -> TextPiece? { pieces.indices.contains(index) ? pieces[index] : nil }

    /// The piece at `index` if it touches the one before it.
    func touching(_ index: Int) -> TextPiece? {
        guard let piece = piece(index), !piece.isSpaced else { return nil }
        return piece
    }

    func text(_ range: Range<Int>) -> String { pieces[range].map(\.text).joined() }

    /// Where the pieces that touch each other end.
    func end(from start: Int) -> Int {
        var end = start + 1
        while touching(end) != nil { end += 1 }
        return min(end, pieces.count)
    }

    func isLetters(_ piece: TextPiece?) -> Bool { piece?.kind == .letters }

    func digits(_ piece: TextPiece?) -> String? {
        if case .number(let whole, nil)? = piece?.kind { whole } else { nil }
    }

    /// True if nothing that belongs to the same word comes at `index`.
    func isEnd(_ index: Int) -> Bool {
        guard let next = touching(index) else { return true }
        return next.kind == .symbol && !["/", "°", "µ", "_"].contains(next.text)
    }

    var isAtStart: Bool {
        guard let last = items.last else { return true }
        if case .mark = last.kind { return true }
        return false
    }

    // MARK: Adding

    mutating func say(_ words: [String]) {
        for (index, word) in words.enumerated() {
            let count = items.count
            say(word)
            if index > 0, count < items.count { items[count].isSameRun = true }
        }
    }

    /// Adds a word, or the words that the hand-written list gives for it.
    mutating func say(_ word: String, isJoined: Bool = false) {
        guard case .words(let words)? = hand[word] else {
            let isLetter = word.count == 1 && word != "a" && word != "I"
            items.append(SpokenItem(
                kind: isLetter ? .letters(word.uppercased(), isPlural: false) : .word(word), isJoined: isJoined))
            return
        }
        for (index, word) in words.enumerated() {
            let isLetter = word.count == 1 && word != "a"
            items.append(SpokenItem(kind: isLetter ? .letters(word, isPlural: false) : .word(word), isSameRun: index > 0))
        }
    }

    mutating func mark(_ mark: Character) {
        // Two pauses in a row are one. The later one counts: "3 mL.," does not happen on purpose.
        if case .mark(let last)? = items.last?.kind, !"()“”".contains(last), !"()“”".contains(mark) {
            if !"?!.…".contains(last) || "?!".contains(mark), last != "?" { items[items.count - 1].kind = .mark(mark) }
            return
        }
        items.append(SpokenItem(kind: .mark(mark)))
    }

    // MARK: Short forms

    /// "e.g.", "and/or", "A-frame": a name with symbols in it that one of the lists has as a whole.
    private mutating func readShortForm() -> Bool {
        if place > 0, touching(place) != nil, isLetters(piece(place - 1)) || digits(piece(place - 1)) != nil { return false }
        let end = min(end(from: place), place + 8)
        guard end - place >= 2 else { return false }
        for stop in stride(from: end, to: place + 1, by: -1) {
            if let next = touching(stop), next.kind != .symbol { continue }
            let text = text(place..<stop)
            let isWhole = hand[text] != nil || text.contains("-") && text.contains(where: \.isLetter) && isKnown(text)
            guard isWhole else { continue }
            say(text)
            place = stop
            // The point of "e.g." is also the end of the sentence if nothing follows.
            if text.hasSuffix("."), piece(place) == nil { mark(".") }
            return true
        }
        return false
    }

    // MARK: Symbols

    private mutating func readSymbol(_ piece: TextPiece) {
        let next = self.piece(place + 1)
        let isLoose = piece.isSpaced && next?.isSpaced != false
        switch piece.text {
        case ".":
            if let part = digits(touching(place + 1)) {
                let isDecimal = piece.isSpaced || place == 0
                say(["point"] + (isDecimal ? NumberWords.each(part) : NumberWords.cardinal(part, accent)))
                place += 2
            } else if touching(place + 1)?.text == "." {
                while touching(place + 1)?.text == "." { place += 1 }
                place += 1
                mark("…")
            } else if !piece.isSpaced, isLetters(self.piece(place - 1)), isLetters(touching(place + 1)) {
                say("dot")
                place += 1
            } else {
                mark(".")
                place += 1
            }
        case "\"":
            items.append(SpokenItem(kind: .mark(isInQuotes ? "”" : "“")))
            isInQuotes.toggle()
            place += 1
        case "(", "[", "{", ")", "]", "}":
            items.append(SpokenItem(kind: .mark("([{".contains(piece.text) ? "(" : ")")))
            place += 1
        case "-" where next?.isSpaced == false && digits(next) != nil || next?.isSpaced == false && isDecimal(next):
            // Not the hyphen of a code, and not "10-5". Those are read together with what is before.
            if piece.isSpaced || place == 0 || self.piece(place - 1)?.kind == .symbol { say("minus") }
            place += 1
        case "-" where isWellRange, "–" where isWellRange:
            say("to")
            place += 1
        case "-", "–", "—":
            if isLoose, place > 0, next != nil { mark("—") } else if piece.text != "-" { mark("—") }
            place += 1
        case "$", "€", "£":
            place += 1
            guard case .number(let whole, let part)? = touching(place)?.kind else { return }
            readNumber(whole, part)
            let name = SpokenSymbols.names[Character(piece.text)] ?? ""
            say(whole == "1" && part == nil ? String(name.dropLast()) : name)
        case "µ", "°":
            if !readUnitAlone() { say(piece.text == "µ" ? "micro" : "degrees"); place += 1 }
        default:
            let character = Character(piece.text)
            place += 1
            if SpokenSymbols.marks.contains(character) {
                mark(character)
            } else if let name = SpokenSymbols.names[character] {
                say(name.split(separator: " ").map(String.init))
            } else {
                say(SpokenSymbols.unicodeName(character).split(separator: " ").map(String.init))
                guesses.append(GuessedWord(word: piece.text, way: .letters))
            }
        }
    }

    /// "A1-A12" and "rows A-H"
    private var isWellRange: Bool {
        func isLetter(_ piece: TextPiece?) -> Bool { piece?.text.count == 1 && piece?.text.first?.isUppercase == true }
        guard touching(place) != nil, isLetter(touching(place + 1)) else { return false }
        if digits(touching(place - 1)) != nil { return isLetter(piece(place - 2)) && digits(touching(place + 2)) != nil }
        return isLetter(piece(place - 1)) && isEnd(place + 2)
            && ["rows", "wells", "lanes", "row"].contains(piece(place - 2)?.text.lowercased())
    }

    private func isDecimal(_ piece: TextPiece?) -> Bool {
        if case .number? = piece?.kind { true } else { false }
    }

    // MARK: Finishing

    /// "C F U" is one word, "CFU". A long run, such as a DNA sequence, stays apart.
    private static func joiningLetters(_ items: [SpokenItem]) -> [SpokenItem] {
        var result: [SpokenItem] = []
        var run: [SpokenItem] = []
        func isSingle(_ item: SpokenItem) -> Bool {
            if case .letters(let text, false) = item.kind { return text.count == 1 }
            return item.kind == .word("I") && !run.isEmpty
        }
        func close() {
            if (2...5).contains(run.count) {
                let text = run.map { item in if case .letters(let text, _) = item.kind { text } else { "I" } }.joined()
                result.append(SpokenItem(kind: .letters(text, isPlural: false), isJoined: run[0].isJoined))
            } else {
                result += run
            }
            run = []
        }
        for item in items {
            if isSingle(item) {
                if !item.isSameRun { close() }
                run.append(item)
                continue
            }
            close()
            result.append(item)
        }
        close()
        return result
    }
}
