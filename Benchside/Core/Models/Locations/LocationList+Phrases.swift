import Foundation

/// Finds locations by the way people say them: "the door of the four degree fridge".
extension LocationList {
    /// Every location the words could mean. More than one is a question for the person.
    func matching(_ phrase: String) -> [Location] {
        let said = Self.words(phrase)
        guard !said.isEmpty else { return [] }
        // The whole phrase as one name comes first, so "Box A" is never lost among "Box A old".
        let exact = all.filter { Self.words($0.name) == said }
        guard exact.isEmpty else { return exact }
        let wanted = Set(said)
        return all.filter { location in
            let own = Set(Self.words(location.name))
            let path = Set(self.path(to: location.id).flatMap { Self.words($0.name) })
            // Every word has to fit somewhere on the way out, and one of them on the location itself.
            // Otherwise "freezer 2" would also mean every box in it.
            guard wanted.isSubset(of: path), !own.isDisjoint(with: wanted) else { return false }
            // The words that are not its own have to come from what it is inside, so a box is not
            // found by its freezer's name plus one letter they share.
            let outer = Set(self.path(to: location.inside).flatMap { Self.words($0.name) })
            return !wanted.isSubset(of: outer)
        }
    }

    /// Saved names that sound or look much like the words, best first, for when nothing matches.
    /// Only ever offered, never used: "box B" is one letter from "box A".
    func close(to phrase: String) -> [Location] {
        let said = Self.words(phrase).joined()
        guard said.count > 1 else { return [] }
        let near = all.compactMap { location -> (Location, Int)? in
            let name = Self.words(location.name).joined()
            let steps = Self.steps(from: said, to: name)
            return steps <= max(1, min(said.count, name.count) / 4) ? (location, steps) : nil
        }
        return near.sorted { $0.1 < $1.1 }.prefix(3).map(\.0)
    }

    /// How many letters have to be changed, added or taken out to get from one to the other.
    private static func steps(from a: String, to b: String) -> Int {
        let b = Array(b)
        var row = Array(0...b.count)
        for (i, letter) in a.enumerated() {
            var corner = row[0]
            row[0] = i + 1
            for j in b.indices {
                let change = corner + (letter == b[j] ? 0 : 1)
                corner = row[j + 1]
                row[j + 1] = min(change, row[j] + 1, row[j + 1] + 1)
            }
        }
        return row[b.count]
    }

    /// True for the location itself and for anything inside it, however deep.
    func contains(_ id: UUID?, in outer: UUID) -> Bool { path(to: id).contains { $0.id == outer } }

    private static let filler: Set<String> = [
        "the", "a", "an", "my", "our", "in", "of", "on", "at", "inside", "from", "to", "called", "location",
    ]
    private static let numbers: [String: String] = [
        "zero": "0", "one": "1", "two": "2", "three": "3", "four": "4", "five": "5", "six": "6", "seven": "7", "eight": "8",
        "nine": "9", "ten": "10", "eleven": "11", "twelve": "12", "twenty": "20", "eighty": "80", "minus": "-",
    ]

    /// "the 4°C fridge" and "four degree fridge" come out the same.
    private static func words(_ text: String) -> [String] {
        let plain = text.lowercased()
            .replacingOccurrences(of: "°c", with: " degree ")
            .replacingOccurrences(of: "°", with: " degree ")
            .replacingOccurrences(of: "−", with: "-")
        var words: [String] = []
        for piece in plain.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "-" }) {
            // The minus of -80 matters. The dash in "4-degree" does not.
            let isNegative = piece.first == "-" && piece.dropFirst().first?.isNumber == true
            for (index, part) in piece.split(separator: "-").enumerated() {
                var word = numbers[String(part)] ?? String(part)
                if word == "degrees" || word == "celsius" { word = "degree" }
                if words.last == "-", word.first?.isNumber == true {
                    words.removeLast()
                    word = "-" + word
                } else if isNegative, index == 0 {
                    word = "-" + word
                }
                if word == "degree", words.last == "degree" { continue }
                words.append(word)
            }
        }
        return words.enumerated().filter { index, word in
            // "A" is an article in "a box" and a name in "box A".
            if word == "a", index > 0, !filler.contains(words[index - 1]) { return true }
            return !filler.contains(word)
        }.map(\.element)
    }
}
