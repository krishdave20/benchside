/// Guesses how a word sounds from its spelling, for words that no list has, such as the name of a
/// sample. The rules are our own. They lean on the endings of chemistry and biology, because that
/// is where unknown words at a bench come from.
struct LetterSounds {
    let accent: SpokenAccent

    /// Sounds are written in one form for both accents: "ɒ" is the o of "hot" and an "ɹ" is always
    /// written. `localized` turns them into the accent at the end.
    func sounds(of word: String) -> String {
        var letters = Self.squeezed(word.lowercased())
        guard !letters.isEmpty else { return "" }
        var ending = ""
        var weight = Weight.byLength
        for (spelling, sounds, place) in Self.endings 
        where letters.count > spelling.count + 1 && letters.suffix(spelling.count) == Array(spelling)[...] {
            let stem = letters.dropLast(spelling.count)
            guard stem.contains(where: Self.isVowel) || place == .onEnding else { continue }
            letters = Array(stem)
            ending = sounds
            weight = place
            break
        }
        let stem = Self.read(letters, hasEnding: !ending.isEmpty)
        return localized(Self.stressing(stem, ending, weight))
    }

    // MARK: Endings

    /// Where the loudest syllable is.
    private enum Weight { case byLength, beforeEnding, onEnding }

    /// The longest first. An ending with the stress on it has the mark in its sounds.
    private static let endings: [(String, String, Weight)] = [
        ("ylation", "əlˈAʃən", .onEnding), ("ization", "əzˈAʃən", .onEnding), ("ation", "ˈAʃən", .onEnding),
        ("cycline", "sˈIklˌin", .onEnding), ("cillin", "sˈɪlɪn", .onEnding), ("mycin", "mˈIsɪn", .onEnding),
        ("micin", "mˈIsɪn", .onEnding), ("ology", "ˈɒləʤi", .onEnding), ("ometer", "ˈɒmətəɹ", .onEnding),
        ("ography", "ˈɒɡɹəfi", .onEnding), ("osis", "ˈOsɪs", .onEnding), ("itis", "ˈItɪs", .onEnding),
        ("azole", "əzˌOl", .byLength), ("amide", "əmˌId", .byLength), ("amine", "əmˌin", .byLength),
        ("tion", "ʃən", .beforeEnding), ("sion", "ʒən", .beforeEnding), ("cian", "ʃən", .beforeEnding),
        ("osome", "əsˌOm", .byLength), ("plasm", "plˌæzəm", .byLength), ("phage", "fˌAʤ", .byLength),
        ("phore", "fˌɔɹ", .byLength), ("zyme", "zˌIm", .byLength), ("cyte", "sˌIt", .byLength), ("gene", "ʤˌin", .byLength),
        ("ical", "ɪkəl", .beforeEnding), ("ity", "əti", .beforeEnding), ("ics", "ɪks", .beforeEnding),
        ("ious", "iəs", .beforeEnding), ("ium", "iəm", .beforeEnding), ("ia", "iə", .beforeEnding), ("ic", "ɪk", .beforeEnding),
        ("able", "əbəl", .byLength), ("ture", "ʧəɹ", .byLength), ("ness", "nəs", .byLength), ("less", "ləs", .byLength),
        ("ment", "mənt", .byLength), ("ase", "ˌAs", .byLength), ("ose", "ˌOs", .byLength), ("ide", "ˌId", .byLength),
        ("ine", "ˌin", .byLength), ("ene", "ˌin", .byLength), ("ate", "ˌAt", .byLength), ("ite", "ˌIt", .byLength),
        ("ize", "ˌIz", .byLength), ("ise", "ˌIz", .byLength), ("ous", "əs", .byLength), ("ing", "ɪŋ", .byLength),
        ("ers", "əɹz", .byLength), ("er", "əɹ", .byLength), ("or", "əɹ", .byLength), ("ol", "ˌɒl", .byLength),
        ("yl", "ɪl", .byLength), ("us", "əs", .byLength), ("um", "əm", .byLength), ("is", "ɪs", .byLength),
        ("in", "ɪn", .byLength), ("on", "ˌɒn", .byLength), ("en", "ən", .byLength), ("an", "ən", .byLength),
        ("al", "əl", .byLength), ("a", "ə", .byLength), ("o", "O", .byLength), ("i", "i", .byLength), ("y", "i", .byLength),
    ]

    // MARK: Letters

    private static func isVowel(_ letter: Character) -> Bool { "aeiouy".contains(letter) }

    /// "wheeeee" is "whee". Longer runs of a letter carry no sound of their own.
    private static func squeezed(_ word: String) -> [Character] {
        word.filter { ("a"..."z").contains($0) }.reduce(into: []) { letters, next in
            if letters.suffix(2) != [next, next] { letters.append(next) }
        }
    }

    /// Letters that make one sound together, the longest first.
    private static let groups: [(String, String)] = [
        ("tch", "ʧ"), ("sch", "ʃ"), ("igh", "I"), ("eigh", "A"), ("ough", "O"), ("augh", "ɔ"), ("eau", "O"), ("eer", "ɪɹ"),
        ("ear", "ɪɹ"), ("air", "ɛɹ"), ("our", "ɔɹ"), ("oor", "ɔɹ"), ("dge", "ʤ"), ("sch", "sk"), ("chr", "kɹ"), ("chl", "kl"),
        ("ch", "ʧ"), ("sh", "ʃ"), ("ph", "f"), ("th", "θ"), ("wh", "w"), ("ck", "k"), ("qu", "kw"), ("gh", "ɡ"), ("rh", "ɹ"),
        ("ng", "ŋ"), ("kn", "n"), ("wr", "ɹ"), ("ee", "i"), ("ea", "i"), ("oo", "u"), ("ou", "W"), ("ow", "W"), ("oi", "Y"),
        ("oy", "Y"), ("ai", "A"), ("ay", "A"), ("ei", "I"), ("ey", "i"), ("ie", "i"), ("oa", "O"), ("oe", "i"), ("ae", "i"),
        ("au", "ɔ"), ("aw", "ɔ"), ("eu", "ju"), ("ew", "ju"), ("ue", "u"), ("ui", "u"), ("ar", "ɑɹ"), ("er", "ɜɹ"), ("ir", "ɜɹ"),
        ("ur", "ɜɹ"), ("or", "ɔɹ"), ("yr", "ɪɹ"),
    ]
    private static let single: [Character: String] = [
        "a": "æ", "b": "b", "d": "d", "e": "ɛ", "f": "f", "h": "h", "i": "ɪ", "j": "ʤ", "k": "k", "l": "l", "m": "m", "n": "n",
        "o": "ɒ", "p": "p", "q": "k", "r": "ɹ", "s": "s", "t": "t", "u": "ʌ", "v": "v", "w": "w", "z": "z",
    ]
    private static let long: [Character: String] = ["a": "A", "e": "i", "i": "I", "o": "O", "u": "u", "y": "I"]
    /// Starts that are said without their first letter.
    private static let silentStarts = ["kn", "gn", "pn", "ps", "pt", "mn", "wr"]

    private static func read(_ letters: [Character], hasEnding: Bool) -> [String] {
        var sounds: [String] = []
        var place = silentStarts.contains(String(letters.prefix(2))) && letters.count > 2 ? 1 : 0
        func letter(_ index: Int) -> Character? { letters.indices.contains(index) ? letters[index] : nil }
        func isSoft(_ index: Int) -> Bool { letter(index).map { "eiy".contains($0) } ?? false }

        while let next = letter(place) {
            defer { place += 1 }
            if let group = groups.first(where: { letters[place...].starts(with: $0.0) }) {
                // The r of "ar" starts the next syllable in "para", and "ng" is two sounds in "ange".
                let follower = letter(place + group.0.count)
                let isWithR = group.0.count == 2 && group.0.hasSuffix("r") && isVowel(group.0.first ?? "r")
                let isBroken = isWithR && follower.map(isVowel) == true
                    || group.0 == "ng" && follower.map { "eiaouy".contains($0) } == true
                if !isBroken {
                    sounds.append(group.1)
                    place += group.0.count - 1
                    continue
                }
            }
            let after = letter(place + 1)
            if after == next, !isVowel(next) { continue }  // The second of a pair is read instead.
            switch next {
            case "c": sounds.append(isSoft(place + 1) ? "s" : "k")
            case "g": sounds.append(isSoft(place + 1) ? "ʤ" : "ɡ")
            case "x": sounds += place == 0 ? ["z"] : ["k", "s"]
            case "s" where place > 0 && letter(place - 1).map(isVowel) == true && after.map(isVowel) == true: sounds.append("z")
            case "y" where place == 0 && after.map(isVowel) == true: sounds.append("j")
            case "e" where place == letters.count - 1 && !hasEnding && sounds.count > 1
                && letters.dropLast().contains(where: isVowel): break
            case _ where isVowel(next):
                // "tape", "tapas" and "tap": long before one consonant and a last e, or at the end.
                let isBeforeLastE = !hasEnding && place == letters.count - 3 && letter(place + 2) == "e" && after.map(isVowel) == false
                let isOpen = after == nil || after.map(isVowel) == true
                let vowel = isBeforeLastE || isOpen ? long[next] : next == "y" ? "ɪ" : single[next]
                sounds.append(vowel ?? "ə")
            default: sounds.append(single[next] ?? "")
            }
        }
        return sounds
    }

    // MARK: Stress

    private static func hasVowel(_ sound: String) -> Bool { Sounds.hasVowel(sound) }

    private static func stressing(_ stem: [String], _ ending: String, _ weight: Weight) -> String {
        var stem = stem
        let vowels = stem.indices.filter { hasVowel(stem[$0]) }
        let after = ending.unicodeScalars.count { Sounds.vowels.contains($0) }
        guard !vowels.isEmpty else {
            let needsStress = after > 0 && !ending.contains("ˈ")
            return stem.joined() + (needsStress ? Sounds.stressed(Sounds.unstressed(ending), loud: true) : ending)
        }
        let strong: Int? = switch weight {
        case .onEnding: nil
        case .beforeEnding: vowels.last
        // The third syllable from the end, or the first of a short word.
        case .byLength: vowels[max(0, vowels.count + after - 3)...].first ?? vowels.last
        }
        for (count, index) in vowels.enumerated() {
            if index == strong {
                stem[index] = "ˈ" + stem[index]
            } else if count == 0, strong != vowels.dropFirst().first {
                stem[index] = "ˌ" + stem[index]
            } else if ["æ", "ɒ", "ʌ", "ɛ"].contains(stem[index]) {
                stem[index] = "ə"
            }
        }
        return stem.joined() + ending
    }

    // MARK: Accents

    private func localized(_ sounds: String) -> String {
        let scalars = Array(sounds.unicodeScalars)
        var result = String.UnicodeScalarView()
        func next(_ index: Int) -> Unicode.Scalar? { scalars.indices.contains(index) ? scalars[index] : nil }
        func isVowel(_ scalar: Unicode.Scalar?) -> Bool { scalar.map(Sounds.vowels.contains) ?? false }
        for (index, scalar) in scalars.enumerated() {
            if accent == .american {
                // The quick t of "water", never before a stressed vowel.
                let isAfterVowel = index > 0 && (isVowel(scalars[index - 1]) || scalars[index - 1] == "ɹ")
                let isQuick = scalar == "t" && isAfterVowel && isVowel(next(index + 1))
                result.append(isQuick ? "ɾ" : scalar == "ɒ" ? "ɑ" : scalar)
                continue
            }
            let isBeforeVowel = next(index + 1).map { $0 == "ˈ" || $0 == "ˌ" } == true || isVowel(next(index + 1))
            switch scalar {
            case "æ": result.append("a")
            case "O": result.append("Q")
            case "ɹ" where !isBeforeVowel && index > 0 && isVowel(scalars[index - 1]):
                if "ɑɔɜɛ".unicodeScalars.contains(scalars[index - 1]) { result.append("ː") }
                if scalars[index - 1] == "ɪ" { result.append("ə") }
            case "i" where index < scalars.count - 1 && next(index + 1) != "ə",
                "ɔ" where next(index + 1) != "ɹ",
                "u":
                result.append(scalar)
                result.append("ː")
            default: result.append(scalar)
            }
        }
        return String(result)
    }
}
