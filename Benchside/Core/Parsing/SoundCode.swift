/// How alike two names sound, however they are spelled. "Cliff" is close to "chlor" and "weston"
/// to "western".
///
/// It is rough on purpose. It only ranks a few names against each other, and whatever it finds is
/// read back before anything happens.
struct SoundCode: Equatable, Sendable {
    /// Consonants in groups that recognizers mix up, and "a" for any vowel.
    let sounds: [Character]

    init(_ text: String) {
        let letters = Array(text.lowercased().filter(\.isLetter))
        var sounds: [Character] = []
        var index = 0
        func at(_ offset: Int) -> Character { index + offset < letters.count ? letters[index + offset] : " " }
        while index < letters.count {
            var length = 1
            let sound: String
            switch (at(0), at(1)) {
            case ("p", "h"): (sound, length) = ("f", 2)
            case ("c", "h") where at(2) == "l" || at(2) == "r": (sound, length) = ("k", 2)
            case ("c", "h"), ("s", "h"): (sound, length) = ("j", 2)
            case ("t", "h"): (sound, length) = ("t", 2)
            case ("c", "k"): (sound, length) = ("k", 2)
            case ("k", "n"), ("w", "r"): (sound, length) = (at(0) == "k" ? "n" : "r", 2)
            case ("c", "e"), ("c", "i"), ("c", "y"): sound = "s"
            case ("g", "e"), ("g", "i"), ("g", "y"): sound = "j"
            case ("c", _), ("k", _), ("q", _): sound = "k"
            case ("x", _): sound = index == 0 ? "s" : "ks"
            case ("a", _), ("e", _), ("i", _), ("o", _), ("u", _), ("y", _): sound = "a"
            case ("h", _): sound = ""
            case (let letter, _): sound = String(letter)
            }
            for letter in sound where sounds.last != letter { sounds.append(letter) }
            index += length
        }
        self.sounds = sounds
    }

    private static let pairs: Set<Set<Character>> = [
        ["b", "p"], ["d", "t"], ["g", "k"], ["v", "f"], ["z", "s"], ["j", "s"], ["j", "t"], ["j", "z"], ["m", "n"], ["l", "r"], ["l", "w"],
        ["r", "w"], ["b", "v"],
    ]

    private static func weight(_ sound: Character) -> Double { sound == "a" ? 0.35 : 1 }

    private static func swap(_ a: Character, _ b: Character) -> Double {
        a == b ? 0 : a == "a" || b == "a" ? 1.2 : pairs.contains([a, b]) ? 0.4 : 1
    }

    /// 0 for the same sounds, and about 1 for nothing in common.
    func distance(to other: SoundCode) -> Double {
        let total = max(sounds.map(Self.weight).reduce(0, +), other.sounds.map(Self.weight).reduce(0, +))
        guard total > 0 else { return 1 }
        var row = other.sounds.reduce(into: [0.0]) { $0.append(($0.last ?? 0) + Self.weight($1)) }
        for sound in sounds {
            var corner = row[0]
            row[0] += Self.weight(sound)
            for (index, letter) in other.sounds.enumerated() {
                let next = min(row[index] + Self.weight(letter), row[index + 1] + Self.weight(sound), corner + Self.swap(sound, letter))
                corner = row[index + 1]
                row[index + 1] = next
            }
        }
        return (row.last ?? total) / total
    }

    /// The two that sound most like `heard`, the closest first. The second is left out unless it is
    /// about as close.
    static func closest(to heard: String, among names: [(name: String, meaning: String)], within limit: Double) -> [String] {
        let code = SoundCode(heard)
        guard code.sounds.count > 1 else { return [] }
        let ranked = names.map { (meaning: $0.meaning, distance: code.distance(to: SoundCode($0.name))) }
            .filter { $0.distance <= limit }.sorted { $0.distance < $1.distance }
        guard let best = ranked.first else { return [] }
        let next = ranked.first { $0.meaning != best.meaning && $0.distance - best.distance < 0.2 }
        return [best.meaning, next?.meaning].compactMap(\.self)
    }
}
