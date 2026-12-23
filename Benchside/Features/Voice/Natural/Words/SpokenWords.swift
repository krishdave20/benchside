import Foundation

/// Turns a line of English into the phonemes that a Kokoro voice reads, on the device.
///
/// A word is looked up in the hand-written list, then in the dictionary, then with its ending taken
/// off. If that fails, it is put together from parts that are known, spelled out if it looks like a
/// code, or guessed from its letters. No word is ever left out, and guesses are reported.
struct SpokenWords: Sendable {
    struct Line: Equatable, Sendable {
        /// Empty only for a text with nothing to say in it.
        let phonemes: String
        /// Words in no list, in the order they were said.
        let guesses: [GuessedWord]
    }

    let accent: SpokenAccent
    let hand: HandWords
    private let book: any WordBook
    private let units: UnitWords
    private let decimalMark: Character

    init(
        accent: SpokenAccent, book: any WordBook, hand: HandWords, units: UnitWords = UnitWords(),
        decimalMark: Character = Locale.autoupdatingCurrent.decimalSeparator?.first ?? "."
    ) {
        self.accent = accent
        self.book = book
        self.hand = hand
        self.units = units
        self.decimalMark = decimalMark
    }

    /// Opens the files in the app. Takes a few milliseconds, so call it when a natural voice is
    /// about to speak for the first time, keep the result, and never call it at launch.
    init(accent: SpokenAccent, bundle: Bundle = .main) throws {
        let name = accent == .british ? "WordBook-British" : "WordBook-American"
        guard let book = bundle.url(forResource: name, withExtension: "words") else { throw WordBookError.missingFile(name) }
        guard let hand = bundle.url(forResource: "HandWords", withExtension: "tsv") else { throw WordBookError.missingFile("HandWords") }
        self.init(
            accent: accent, book: try PackedWordBook(url: book),
            hand: HandWords(text: try String(contentsOf: hand, encoding: .utf8), accent: accent))
    }

    // MARK: Lines

    func line(for text: String) -> Line {
        var reader = LabReader(
            text, accent: accent, hand: hand, units: units, decimalMark: decimalMark, isKnown: { listed($0, as: []) != nil })
        let items = reader.read()
        var guesses = reader.guesses
        var spoken: [String] = []
        // From the end, because "the" and "to" depend on the sound that follows.
        var isVowelNext: Bool?
        for index in items.indices.reversed() {
            let sounds: String
            switch items[index].kind {
            case .mark(let mark):
                sounds = String(mark)
                if !"()“”".contains(mark) { isVowelNext = nil }
            case .letters(let letters, let isPlural):
                sounds = spelled(letters, isPlural: isPlural)
                if items[index].isGuess { guesses.append(GuessedWord(word: letters, way: .letters)) }
            case .word(let word):
                let before = index > 0 ? Self.word(items[index - 1]) : nil
                let after = index + 1 < items.count ? Self.word(items[index + 1]) : nil
                let small = smallWord(word, isVowelNext: isVowelNext)
                let earlier = index > 1 && before != nil ? Self.word(items[index - 2]) : nil
                let roles = WordRoles.roles(of: word, before: before, after: after, earlier: earlier)
                // The "re" of "re-spin" is not the word "re".
                let isStart = index + 1 < items.count && items[index + 1].isJoined
                let found = (small ?? (isStart ? WordParts.start(word.lowercased(), accent) : nil)).map { ($0, nil) }
                    ?? self.sounds(of: word, as: roles)
                sounds = found.0
                if let way = found.1 { guesses.append(GuessedWord(word: word, way: way)) }
            }
            if let first = sounds.unicodeScalars.first(where: { Sounds.vowels.contains($0) || Sounds.consonants.contains($0) }) {
                isVowelNext = Sounds.vowels.contains(first)
            }
            spoken.append(sounds)
        }
        return Line(phonemes: joined(items, spoken.reversed()), guesses: Self.inOrder(guesses, in: text))
    }

    /// The word itself, "" for letters, which are not a cue for anything, and nil for a pause.
    private static func word(_ item: SpokenItem) -> String? {
        switch item.kind {
        case .word(let word): word
        case .letters: ""
        case .mark: nil
        }
    }

    private static func inOrder(_ guesses: [GuessedWord], in text: String) -> [GuessedWord] {
        var seen: Set<GuessedWord> = []
        let unique = guesses.filter { seen.insert($0).inserted }
        let places = unique.map { text.range(of: $0.word, options: .caseInsensitive)?.lowerBound ?? text.endIndex }
        return zip(unique, places).enumerated().sorted { ($0.element.1, $0.offset) < ($1.element.1, $1.offset) }.map(\.element.0)
    }

    private func joined(_ items: [SpokenItem], _ spoken: [String]) -> String {
        var result = ""
        var isOpen = true
        for (item, sounds) in zip(items, spoken) {
            if case .mark(let mark) = item.kind {
                if "(“".contains(mark) {
                    result += (isOpen ? "" : " ") + sounds
                    isOpen = true
                } else {
                    result += mark == "—" && !isOpen ? " —" : sounds
                    isOpen = false
                }
                continue
            }
            if item.isJoined, !isOpen {
                // The two halves of "well-mixed" share one main stress.
                let last = result.lastIndex(of: " ").map { result.index(after: $0) } ?? result.startIndex
                result = result[..<last] + Sounds.softened(String(result[last...])) + sounds
            } else {
                result += (isOpen ? "" : " ") + sounds
            }
            isOpen = false
        }
        return result
    }

    // MARK: Words

    /// Words that change with the sound that follows.
    private func smallWord(_ word: String, isVowelNext: Bool?) -> String? {
        switch word.lowercased() {
        case "a": "ɐ"
        case "an" where word != "AN": "ɐn"
        case "the": isVowelNext == true ? "ði" : "ðə"
        case "to": isVowelNext.map { $0 ? "tʊ" : "tə" }
        case "in": (isVowelNext == nil ? "ˈ" : "") + "ɪn"
        case "am": isVowelNext == nil ? nil : "ɐm"
        case "i": "ˌI"
        default: nil
        }
    }

    private func sounds(of word: String, as roles: [WordRole]) -> (String, GuessedWord.Way?) {
        if let sounds = listed(word, as: roles) { return (weighted(sounds, word), nil) }
        let small = word.lowercased()
        let isCapitals = word.count > 1 && word.allSatisfy { $0.isUppercase || $0 == "'" }
        // "TBE" is a name. "WHEEEE" is a shout.
        if isCapitals && word.count <= 5 || word.count <= 2 { return (spelled(word, isPlural: false), .letters) }
        if let sounds = fromParts(small) { return (sounds, .parts) }
        if !small.contains(where: { "aeiouy".contains($0) }), small.count <= 8 { return (spelled(word, isPlural: false), .letters) }
        // "Bo's": the ending is not part of the name.
        let isOwner = small.hasSuffix("'s")
        let guess = LetterSounds(accent: accent).sounds(of: isOwner ? String(small.dropLast(2)) : small)
        guard Sounds.hasVowel(guess) else { return (spelled(word, isPlural: false), .letters) }
        return (isOwner ? Sounds.plural(guess, accent) : guess, .spelling)
    }

    /// Capitals add some weight, as they did in the texts these voices learned from.
    private func weighted(_ sounds: String, _ word: String) -> String {
        guard word.first?.isUppercase == true else { return sounds }
        return Sounds.stressed(sounds, loud: word.count > 1 && word == word.uppercased())
    }

    private func spelled(_ letters: String, isPlural: Bool) -> String {
        let names = letters.uppercased().compactMap { letter -> String? in
            if case .sounds(let sounds)? = hand[String(letter)] { return sounds }
            // A letter of an alphabet that has no Latin form.
            let name = SpokenSymbols.unicodeName(letter).split(separator: " ").compactMap { listed(String($0), as: []) }
            return letter == "'" ? nil : name.isEmpty ? listed("symbol", as: []) : name.joined()
        }
        let text = Sounds.spelled(names)
        return isPlural ? Sounds.plural(text, accent) : text
    }

    /// The hand-written list, the dictionary, and both with an ending added. Nil for other words.
    private func listed(_ word: String, as roles: [WordRole]) -> String? {
        if let sounds = whole(word, as: roles) { return sounds }
        let small = word.lowercased()
        for (ending, stems) in WordParts.stems(of: small) {
            for stem in stems where stem.count > 1 {
                // An ending says what the word was: the "used" of "reused" is a verb.
                guard let sounds = whole(stem, as: ending == .plural ? roles : [.verb]) else { continue }
                switch ending {
                case .plural: return Sounds.plural(sounds, accent)
                case .past: return Sounds.past(sounds, accent)
                case .ongoing: return Sounds.ongoing(sounds, accent, endsInR: stem.hasSuffix("r") || stem.hasSuffix("re"))
                }
            }
        }
        return nil
    }

    private func whole(_ word: String, as roles: [WordRole]) -> String? {
        if case .sounds(let sounds)? = hand[word] { return sounds }
        let small = word.lowercased()
        let found = book.sounds(of: word) ?? (small == word ? nil : book.sounds(of: small))
            ?? (word.count > 1 ? book.sounds(of: small.prefix(1).uppercased() + small.dropFirst()) : nil)
        guard let sounds = found?.sounds(as: roles) else { return nil }
        // "US" can be a country or a shout. Small everyday words are never spelled out.
        guard sounds.isEmpty else { return sounds }
        return WordParts.everyday.contains(small) ? found?.usual : spelled(word, isPlural: false)
    }

    // MARK: Endings and parts

    /// "Freezerbox" from "freezer" and "box", "repipette" from "re" and "pipette".
    private func fromParts(_ word: String) -> String? {
        guard (6...40).contains(word.count), word.allSatisfy(\.isLetter) else { return nil }
        for (ending, american, british) in WordParts.ends where word.hasSuffix(ending) {
            let stem = String(word.dropLast(ending.count))
            guard stem.count > 2, let sounds = listed(stem, as: [.verb]) ?? listed(stem + "e", as: [.verb]) else { continue }
            let end = accent == .british ? british : american
            return sounds + (accent == .british && sounds.hasSuffix("ː") && ending.hasPrefix("er") && stem.hasSuffix("r") ? "ɹ" : "") + end
        }
        // Two halves of a fair size, with the first as long as it can be.
        let letters = Array(word)
        for cut in stride(from: letters.count - 3, through: 3, by: -1) {
            let first = String(letters[..<cut])
            let second = String(letters[cut...])
            guard first.count > 3 || second.count > 3,
                let start = listed(first, as: []), let end = listed(second, as: []) else { continue }
            return Sounds.stressed(start, loud: true) + Sounds.softened(end)
        }
        for (start, american, british) in WordParts.starts where word.hasPrefix(start) {
            let rest = String(word.dropFirst(start.count))
            guard rest.count > 3, let sounds = listed(rest, as: [.verb]) else { continue }
            return (accent == .british ? british : american) + sounds
        }
        return nil
    }
}
