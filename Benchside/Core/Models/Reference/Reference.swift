import Foundation

/// The reference book. Everything in it came from a file in the app or the lexicon, so it works with
/// no signal, and every fact names its source.
///
/// Voice needs two calls: `Reference.bundled(lexicon:)` once, then `answer(about:)`.
struct Reference: Sendable {
    let version: String
    let weights: AtomicWeightTable
    let entries: [ReferenceEntry]

    /// Name, in small letters without spaces, to positions in `entries`.
    private let names: [String: [Int]]
    /// Element symbols and formulas. Capitals matter here: Co is cobalt and CO is not.
    private let written: [String: [Int]]
    /// Every name with its position, for searching.
    private let lines: [Line]

    struct Line: Sendable {
        let key: String
        /// Where each word starts, so "chl" finds "sodium chloride".
        let words: [String]
        let position: Int
    }

    init(version: String, weights: AtomicWeightTable, entries: [ReferenceEntry]) throws {
        self.version = version
        self.weights = weights
        self.entries = entries
        guard Set(entries.map(\.id)).count == entries.count else { throw ReferenceError.repeated("entry") }

        var names: [String: [Int]] = [:]
        var written: [String: [Int]] = [:]
        var lines: [Line] = []
        for (position, entry) in entries.enumerated() {
            var keys: Set<String> = []
            for name in [entry.name] + entry.synonyms {
                let key = Self.key(name)
                guard !key.isEmpty, keys.insert(key).inserted else { continue }
                names[key, default: []].append(position)
                let words = name.split { !$0.isLetter && !$0.isNumber }.map { Self.key(String($0)) }
                lines.append(Line(key: key, words: words, position: position))
            }
            if entry.kind == .element, case .text(let symbol, _)? = entry.facts.first(where: { $0.kind == .symbol })?.value {
                written[symbol, default: []].append(position)
            } else if let formula = entry.formula, !formula.isOrganic {
                written[formula.plain, default: []].append(position)
            }
        }
        self.names = names
        self.written = written
        self.lines = lines
    }

    // MARK: Asking

    /// What the book says about a subject: "sodium chloride", "EDTA", "(NH4)2SO4". Nil if it has
    /// nothing. When the words fit several things, the caller has to ask which, and says none of them.
    func answer(about subject: String) -> ReferenceAnswer? {
        let subject = Self.subject(subject)
        // "NaCl)" is a formula with a mistake in it. Dropping the bracket would be a guess.
        guard !isBrokenFormula(subject) else { return nil }
        let positions = Set(names[Self.key(subject)] ?? []).union(writtenMatches(subject)).sorted()
        if positions.count == 1 { return .found(entries[positions[0]]) }
        if positions.count > 1 { return .choose(.severalFit, positions.map { entries[$0] }) }
        if let sum = try? mass(of: subject), let entry = try? entry(for: sum) {
            return sum.formula.mayBeShortName ? .choose(.mayBeShortName, [entry]) : .found(entry)
        }
        let close = misspelled(subject)
        return close.isEmpty ? nil : .choose(.spelling, close)
    }

    /// Adds up a formula that was typed. Throws the reason when it cannot be read.
    func mass(of formula: String) throws(ChemicalFormula.Problem) -> FormulaMass {
        try weights.molarMass(of: try weights.formula(formula))
    }

    /// Why a formula could not be read, for words that look like someone meant one. Nil for a
    /// formula that is fine, and for ordinary words.
    func problem(with text: String) -> ChemicalFormula.Problem? {
        let letters = text.contains(where: \.isLetter)
        guard letters, !text.trimmed.contains(where: \.isWhitespace) || text.contains("·"),
            text.contains(where: { $0.isNumber || "()[]·+^".contains($0) })
                || text.trimmed.count <= 3 && text.contains(where: \.isUppercase) else { return nil }
        do { _ = try mass(of: text) } catch { return error }
        return nil
    }

    /// One word with brackets or signs in it that does not read as a formula and is nobody's name.
    func isBrokenFormula(_ text: String) -> Bool {
        guard text.contains(where: { "()[]·+^".contains($0) }), !text.contains(where: \.isWhitespace),
            (try? weights.formula(text)) == nil else { return false }
        return !entries.contains { ([$0.name] + $0.synonyms).contains { $0.lowercased() == text.lowercased() } }
    }

    /// Entries for a list that updates while someone types. Best first.
    func search(_ text: String, limit: Int = 12) -> [ReferenceEntry] {
        let wanted = Self.key(text)
        guard !wanted.isEmpty, limit > 0 else { return [] }
        var best: [Int: Int] = [:]
        for position in writtenMatches(text.trimmed) { best[position] = 0 }
        for line in lines {
            let rank: Int
            if line.key == wanted { rank = 0 }
            else if line.key.hasPrefix(wanted) { rank = 1 }
            else if line.words.contains(where: { $0.hasPrefix(wanted) }) { rank = 2 }
            else if wanted.count >= 3, line.key.contains(wanted) { rank = 3 }
            else { continue }
            best[line.position] = min(rank, best[line.position] ?? rank)
        }
        guard !best.isEmpty else { return Array(misspelled(text).prefix(limit)) }
        return best.sorted { ($0.value, $0.key) < ($1.value, $1.key) }.prefix(limit).map { entries[$0.key] }
    }

    private func writtenMatches(_ text: String) -> [Int] {
        if let found = written[text] { return found }
        // "CaCl2.2H2O" and "CaCl₂·2H₂O" are the same formula.
        return (try? weights.formula(text)).flatMap { written[$0.plain] } ?? []
    }

    private func entry(for sum: FormulaMass) throws -> ReferenceEntry {
        try ReferenceEntry(
            id: "formula/\(sum.formula.plain)", kind: .formula, name: sum.formula.screen,
            facts: [ReferenceFact(kind: .computedMass, value: .computed(sum), source: weights.source)])
    }

    // MARK: Spelling

    /// Names a letter or two away, closest first. These are only ever offered as a question.
    private func misspelled(_ text: String) -> [ReferenceEntry] {
        let wanted = Self.key(text)
        // "NaCl2" is one letter from CaCl2 and a different thing, so anything with a digit is left alone.
        guard wanted.count >= 5, !wanted.contains(where: \.isNumber) else { return [] }
        let allowed = wanted.count >= 9 ? 2 : 1
        let letters = Array(wanted)
        var best: [Int: Int] = [:]
        for line in lines where abs(line.key.count - letters.count) <= allowed && !line.key.contains(where: \.isNumber) {
            let distance = Self.distance(letters, Array(line.key))
            if distance <= allowed { best[line.position] = min(distance, best[line.position] ?? distance) }
        }
        let closest = best.values.min()
        return best.filter { $0.value == closest }.keys.sorted().prefix(6).map { entries[$0] }
    }

    /// How many letters to add, drop, change or swap to get from one word to the other.
    static func distance(_ a: [Character], _ b: [Character]) -> Int {
        guard !a.isEmpty, !b.isEmpty else { return max(a.count, b.count) }
        var before: [Int] = []
        var last = Array(0...b.count)
        for i in 1...a.count {
            var row = [i]
            for j in 1...b.count {
                var cost = min(last[j] + 1, row[j - 1] + 1, last[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
                if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] { cost = min(cost, before[j - 2] + 1) }
                row.append(cost)
            }
            (before, last) = (last, row)
        }
        return last[b.count]
    }

    // MARK: Words

    /// Small letters and digits only, with Greek letters spelled out, as the lexicon does it.
    static func key(_ text: String) -> String {
        text.lowercased().reduce(into: "") { key, character in
            switch character {
            case "α": key += "alpha"
            case "β": key += "beta"
            case "\u{00B5}", "\u{03BC}": key += "u"
            default: if character.isLetter || character.isNumber { key.append(character) }
            }
        }
    }

    /// Takes off "the" and a question mark. "a" stays, because it may be part of a name.
    private static func subject(_ text: String) -> String {
        var text = text.trimmed
        while let last = text.last, "?!".contains(last) { text = String(text.dropLast()).trimmed }
        if text.lowercased().hasPrefix("the ") { text = String(text.dropFirst(4)).trimmed }
        return text
    }
}

enum ReferenceAnswer: Hashable, Sendable {
    enum Reason: Hashable, Sendable {
        /// Forms of one chemical, or two things with one name.
        case severalFit
        /// Nothing has that name, and these are close.
        case spelling
        /// It can be read as a formula, but it may be a short name such as PBS. There is one entry.
        case mayBeShortName
    }

    case found(ReferenceEntry)
    /// Ask which one. Never pick for the person.
    case choose(Reason, [ReferenceEntry])
}
