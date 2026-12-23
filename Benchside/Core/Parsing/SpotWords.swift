/// A spot said together with its box: "Box A, C4", "C four of box A" or "the next free one in
/// box A". Only the feature knows which names are saved, so it has to look for a location called
/// all of this before it takes a part of it for a spot.
struct SpotWords: Hashable, Sendable {
    enum Spot: Hashable, Sendable {
        case well(Well)
        case nextFree
    }

    let spot: Spot
    /// The words without the spot. Nil if only the spot was said.
    let place: String?

    init?(_ phrase: String) {
        let tokens = Tokenizer.tokens(in: phrase)
        guard let (spot, range) = Self.nextFree(tokens) ?? Self.well(tokens) else { return nil }
        self.spot = spot
        var rest = tokens
        rest.removeSubrange(range)
        while let first = rest.first, Self.joining.contains(first.word) { rest.removeFirst() }
        while let last = rest.last, Self.joining.contains(last.word) { rest.removeLast() }
        place = rest.isEmpty ? nil : rest.map(\.text).joined(separator: " ")
    }

    /// What was said before, with a reply added to it. "Box A, C4" and then "D2" is "Box A D2".
    /// Any other reply takes the place of all of it, because it may name another box.
    static func joining(_ old: String?, _ reply: String) -> String {
        guard let old, let before = SpotWords(old) else {
            guard let old, let new = SpotWords(reply), new.place == nil else { return reply }
            return "\(old) \(reply)"
        }
        if let new = SpotWords(reply), new.place == nil { return before.place.map { "\($0) \(reply)" } ?? reply }
        // "Which box is C4 in?"
        guard before.place == nil, SpotWords(reply) == nil else { return reply }
        return "\(reply) \(old)"
    }

    private static let joining: Set = ["in", "of", "on", "at", "the", "to", "into", "inside", "spot", "position", "slot", "well"]
    private static let nouns: Set = ["spot", "one", "position", "slot", "place", "space", "well"]

    private static func nextFree(_ tokens: [Token]) -> (Spot, Range<Int>)? {
        for index in tokens.indices.dropLast()
        where ["next", "first"].contains(tokens[index].word) && ["free", "empty", "open"].contains(tokens[index + 1].word) {
            let hasNoun = index + 2 < tokens.count && nouns.contains(tokens[index + 2].word)
            return (.nextFree, index..<index + (hasNoun ? 3 : 2))
        }
        return nil
    }

    /// The last one said, because "box B2 C4" ends with the spot.
    private static func well(_ tokens: [Token]) -> (Spot, Range<Int>)? {
        // In "C4 of box B2" it comes first.
        if let (spot, range) = well(tokens, at: 0), range.upperBound < tokens.count,
            joining.contains(tokens[range.upperBound].word)
        {
            return (spot, range)
        }
        return tokens.indices.reversed().lazy.compactMap { well(tokens, at: $0) }.first
    }

    private static func well(_ tokens: [Token], at index: Int) -> (Spot, Range<Int>)? {
        guard index < tokens.count else { return nil }
        if let well = together(tokens[index].word) { return (.well(well), index..<index + 1) }
        guard let row = row(tokens[index].word), let number = number(tokens, at: index + 1),
            let well = well(row, number.column)
        else { return nil }
        // "A 4 degree fridge" is no spot.
        guard number.end == tokens.count || joining.contains(tokens[number.end].word) else { return nil }
        // "Box B 4" could be the box or the row, so it is neither.
        guard index == 0 || !ThingRules.containers.contains(tokens[index - 1].word) else { return nil }
        return (.well(well), index..<number.end)
    }

    /// "c4"
    private static func together(_ word: String) -> Well? {
        guard let row = word.first.flatMap({ row(String($0)) }), let column = Int(word.dropFirst()),
            word.dropFirst().allSatisfy(\.isNumber)
        else { return nil }
        return well(row, column)
    }

    private static func well(_ row: Int, _ column: Int) -> Well? {
        GridShape.columnLimit.contains(column) ? Well(row: row, column: column - 1) : nil
    }

    /// Recognizers write a single letter as the word it sounds like.
    private static let soundsLike = ["see": "c", "sea": "c", "bee": "b", "be": "b", "dee": "d", "gee": "g"]

    private static func row(_ word: String) -> Int? {
        let letter = soundsLike[word] ?? word
        guard letter.count == 1, let value = letter.unicodeScalars.first?.value, (97...112).contains(value) else { return nil }
        return Int(value) - 97
    }

    private static func number(_ tokens: [Token], at index: Int) -> (column: Int, end: Int)? {
        if index < tokens.count, tokens[index].word == "for" { return (4, index + 1) }
        guard let number = NumberReader.read(tokens, at: index), let column = Int(exactly: number.value) else { return nil }
        return (column, number.end)
    }
}
