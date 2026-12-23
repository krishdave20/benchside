import Foundation

/// One voice: a table with a row for every phoneme count from 1 to 510. The model takes the
/// row that fits the length of the text.
struct VoiceStyles: Sendable {
    static let width = 256
    private let values: [Float]

    /// Reads a voice file: 32-bit floats, little-endian like every iPhone, with no header.
    init(data: Data) throws {
        let rowSize = Self.width * MemoryLayout<Float>.size
        guard !data.isEmpty, data.count.isMultiple(of: rowSize) else { throw NaturalSpeechError.badVoiceFile }
        var values = [Float](repeating: 0, count: data.count / MemoryLayout<Float>.size)
        _ = values.withUnsafeMutableBytes { data.copyBytes(to: $0) }
        self.values = values
    }

    /// The average of some voices, which is a voice too.
    init(blending voices: [VoiceStyles]) throws {
        guard let first = voices.first, voices.allSatisfy({ $0.values.count == first.values.count }) else {
            throw NaturalSpeechError.badVoiceFile
        }
        values = first.values.indices.map { place in
            voices.reduce(0) { $0 + $1.values[place] } / Float(voices.count)
        }
    }

    var rows: Int { values.count / Self.width }

    func row(phonemeCount: Int) -> [Float] {
        let row = min(max(phonemeCount, 1), rows) - 1
        return Array(values[row * Self.width..<(row + 1) * Self.width])
    }
}
