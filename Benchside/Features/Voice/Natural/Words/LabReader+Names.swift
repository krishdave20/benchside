// Names, short forms and codes.

extension LabReader {
    private static let shortened: Set = ["vs", "approx", "dr", "conc", "temp", "vol", "min", "sec", "hr", "no", "fig", "ca"]
    /// The ones that turn up in the formulas of buffers and salts.
    private static let elements: Set = [
        "H", "Li", "B", "C", "N", "O", "F", "Na", "Mg", "Al", "Si", "P", "S", "Cl", "K", "Ca", "Cr", "Mn", "Fe", "Co", "Ni", "Cu",
        "Zn", "Se", "Br", "Mo", "Ag", "Cd", "Cs", "I", "Ba", "Au", "Hg", "Pb",
    ]

    /// `place` is at the letters.
    mutating func readLetters(_ text: String) {
        if text.count == 1, readSingleLetter(text) { return }
        if hand[text] == nil, readUnitAlone() { return }
        // The second half of "well-mixed" runs on from the first.
        let isJoined = touching(place) != nil && piece(place - 1)?.text == "-" && touching(place - 1) != nil
            && isLetters(piece(place - 2))
        let isInCode = touching(place) != nil && digits(piece(place - 1)) != nil || digits(touching(place + 1)) != nil
        place += 1
        if text.count > 1, Self.shortened.contains(text.lowercased()) { skipPoint() }
        readName(text, isInCode: isInCode, isJoined: isJoined)
    }

    /// Skips the point of "vs. " when the sentence goes on.
    private mutating func skipPoint() {
        guard touching(place)?.text == ".", let next = piece(place + 1), next.isSpaced else { return }
        if next.kind != .letters || next.text.first?.isLowercase == true { place += 1 }
    }

    private mutating func readSingleLetter(_ text: String) -> Bool {
        let isUpper = text.first?.isUppercase == true
        let next = piece(place + 1)
        if touching(place) == nil || piece(place - 1)?.kind == .symbol, next?.text == ".", next?.isSpaced == false {
            // "U.S.A." and "a.m."
            var letters = text
            var end = place + 2
            while let more = touching(end), isLetters(more), more.text.count == 1, touching(end + 1)?.text == "." {
                letters += more.text
                end += 2
            }
            if letters.count > 1 {
                items.append(SpokenItem(kind: .letters(letters.uppercased(), isPlural: false)))
                place = end
                if piece(end).map({ $0.isSpaced && $0.text.first?.isUppercase == true }) ?? true { mark(".") }
                return true
            }
            // "E. coli"
            if isUpper, let name = piece(place + 2), isLetters(name), name.text.count > 1, name.text.first?.isLowercase == true {
                items.append(SpokenItem(kind: .letters(text, isPlural: false)))
                place += 2
                return true
            }
        }
        let isAlone = touching(place) == nil && !(next?.isSpaced == false && next.map { $0.kind != .symbol || $0.text == "-" } == true)
        // "C F U", as the app writes short names for a voice.
        let run = letterRun(around: place)
        let isInRun = isAlone && run.count >= (isUpper ? 2 : 3)
        let isAfterLetter = isInRun && place > run.lowerBound
        let isArticle = isAlone && (text == "a" || text == "A" && isAtStart && isLetters(next) && next?.text.first?.isLowercase == true)
        place += 1
        if isArticle, !isInRun || isUpper && !isAfterLetter {
            items.append(SpokenItem(kind: .word("a")))
        } else if text == "I", isAlone {
            items.append(SpokenItem(kind: .word("I"), isSameRun: isAfterLetter))
        } else {
            items.append(SpokenItem(kind: .letters(text.uppercased(), isPlural: false), isSameRun: isAfterLetter))
        }
        return true
    }

    /// The single letters in a row, all small or all capitals, that the one at `index` is part of.
    private func letterRun(around index: Int) -> ClosedRange<Int> {
        let isUpper = piece(index)?.text.first?.isUppercase
        func belongs(_ index: Int) -> Bool {
            guard let piece = piece(index), isLetters(piece), piece.isSpaced else { return false }
            return piece.text.count == 1 && piece.text.first?.isUppercase == isUpper
        }
        var low = index
        var high = index
        while belongs(low - 1), index - low < 6 { low -= 1 }
        while belongs(high + 1), high - index < 6 { high += 1 }
        return low...high
    }

    private mutating func readName(_ text: String, isInCode: Bool, isJoined: Bool) {
        let capitals = text.filter(\.isUppercase).count
        let isMixed = capitals > 0 && capitals < text.count && !(capitals == 1 && text.first?.isUppercase == true)
        if hand[text] != nil || !isMixed && !isInCode {
            say(text, isJoined: isJoined && hand[text].map { if case .words = $0 { false } else { true } } ?? isJoined)
            return
        }
        // "PCRs", "PCR's"
        for ending in ["'s", "s"] where text.hasSuffix(ending) {
            let stem = text.dropLast(ending.count)
            guard stem.suffix(2).allSatisfy(\.isUppercase), stem.count >= 2 else { continue }
            readParts(String(stem))
            if case .letters(let letters, _)? = items.last?.kind { items[items.count - 1].kind = .letters(letters, isPlural: true) }
            return
        }
        if isMixed, isKnown(text) { say(text) } else { readParts(text) }
    }

    /// "pUC" is "p U C", "mCherry" is "m cherry" and "NaOH" goes letter by letter.
    private mutating func readParts(_ text: String) {
        let parts = Self.parts(of: text)
        if parts.count > 1, Self.isFormula(text) {
            items.append(SpokenItem(kind: .letters(text.uppercased(), isPlural: false)))
            return
        }
        for (index, part) in parts.enumerated() {
            let isCapitals = part.allSatisfy(\.isUppercase)
            let hasVowel = part.lowercased().contains { "aeiouy".contains($0) }
            if part.count > 1, hand[part] != nil {
                say(part)
            } else if isCapitals || part.count < 3 || !hasVowel {
                items.append(SpokenItem(
                    kind: .letters(part.uppercased(), isPlural: false), isSameRun: index > 0,
                    isGuess: !isCapitals && part.count > 1))
            } else {
                say(part)
            }
        }
    }

    /// Cuts before a capital that starts a word: "eGFP" is "e", "GFP" and "TopCount" is "Top", "Count".
    static func parts(of text: String) -> [String] {
        let letters = Array(text)
        var parts: [String] = []
        for (index, letter) in letters.enumerated() {
            let isAfterSmall = index > 0 && letters[index - 1].isLowercase
            let isBeforeSmall = index > 0 && index + 1 < letters.count && letters[index + 1].isLowercase
            if parts.isEmpty || letter.isUppercase && (isAfterSmall || isBeforeSmall) {
                parts.append(String(letter))
            } else {
                parts[parts.count - 1].append(letter)
            }
        }
        return parts
    }

    static func isFormula(_ text: String) -> Bool {
        var rest = Substring(text)
        while !rest.isEmpty {
            guard let length = [2, 1].first(where: { rest.count >= $0 && elements.contains(String(rest.prefix($0))) }) else { return false }
            rest = rest.dropFirst(length)
        }
        return true
    }
}
