import Foundation

/// A dictionary in one packed file, made by `Tools/WordBook/build_wordbook.py`, which describes
/// the layout. The file is mapped: iOS reads only the pages that a lookup touches, and can drop
/// them again when memory is short.
struct PackedWordBook: WordBook {
    private static let wordsPerBlock = 16

    let count: Int
    private let data: Data
    private let symbols: [Unicode.Scalar]
    private let blockCount: Int
    private let starts: Int
    private let blocks: Int

    init(url: URL) throws { try self.init(data: Data(contentsOf: url, options: .alwaysMapped)) }

    init(data: Data) throws {
        guard data.startIndex == 0, data.count > 13, data.prefix(4) == Data("EWB1".utf8) else { throw WordBookError.damaged }
        self.data = data
        count = Self.number(in: data, at: 4)
        blockCount = Self.number(in: data, at: 8)
        let symbolCount = Int(data[12])
        starts = 13 + symbolCount * 4
        blocks = starts + blockCount * 4
        guard count > 0, blockCount == (count - 1) / Self.wordsPerBlock + 1, blocks < data.count else {
            throw WordBookError.damaged
        }
        symbols = try (0..<symbolCount).map { place in
            guard let symbol = Unicode.Scalar(UInt32(Self.number(in: data, at: 13 + place * 4))) else {
                throw WordBookError.damaged
            }
            return symbol
        }
    }

    func sounds(of word: String) -> WordSounds? {
        let wanted = Array(word.utf8)
        guard !wanted.isEmpty else { return nil }
        // The last block that starts at or before the word.
        var low = 0
        var high = blockCount
        while high - low > 1 {
            let middle = (low + high) / 2
            guard let first = entry(at: start(of: middle), after: []) else { return nil }
            if wanted.lexicographicallyPrecedes(first.word) { high = middle } else { low = middle }
        }
        var position = start(of: low)
        var before: [UInt8] = []
        for _ in 0..<Self.wordsPerBlock {
            guard let entry = entry(at: position, after: before) else { return nil }
            if entry.word == wanted { return read(entry.sounds) }
            before = entry.word
            position = entry.sounds.upperBound
        }
        return nil
    }

    // MARK: Bytes

    /// Four bytes, the smallest first. The place in the file need not be a multiple of four.
    private static func number(in data: Data, at place: Int) -> Int {
        (0..<4).reduce(0) { $0 | Int(data[place + $1]) << (8 * $1) }
    }

    private func start(of block: Int) -> Int { blocks + Self.number(in: data, at: starts + block * 4) }

    /// Nil at the end of the file, and for lengths that point outside it.
    private func entry(at place: Int, after before: [UInt8]) -> (word: [UInt8], sounds: Range<Int>)? {
        guard place + 2 <= data.count else { return nil }
        let shared = Int(data[place])
        let length = place + 2 + Int(data[place + 1])
        guard shared <= before.count, length < data.count else { return nil }
        let end = length + 1 + Int(data[length])
        guard end <= data.count else { return nil }
        return (Array(before.prefix(shared)) + data[place + 2..<length], length + 1..<end)
    }

    private func read(_ range: Range<Int>) -> WordSounds? {
        var parts = data[range].split(separator: 0, omittingEmptySubsequences: false)[...]
        func text(_ bytes: Data) -> String {
            var text = String.UnicodeScalarView()
            for byte in bytes where (1...symbols.count).contains(Int(byte)) { text.append(symbols[Int(byte) - 1]) }
            return String(text)
        }
        guard let first = parts.popFirst(), !first.isEmpty else { return nil }
        var others: [WordRole: String] = [:]
        for part in parts {
            guard let letter = part.first, let role = WordRole(rawValue: Character(Unicode.Scalar(letter))) else { continue }
            others[role] = text(part.dropFirst())
        }
        return WordSounds(usual: text(first), others: others)
    }
}
