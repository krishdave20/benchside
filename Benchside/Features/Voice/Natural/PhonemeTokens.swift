import Foundation

/// Turns a phoneme string into the numbers a Kokoro model reads. The table comes from the
/// `tokenizer.json` published with the model.
struct PhonemeTokens: Sendable {
    /// The most phonemes the model takes at once. That is about 30 seconds of speech.
    static let limit = 510

    /// Keyed by Unicode scalar, not Character: Swift would glue a combining mark to the letter
    /// before it, and the model wants them apart.
    private let ids: [Unicode.Scalar: Int64]

    init(tokenizerJSON data: Data) throws {
        struct File: Decodable {
            struct Model: Decodable { let vocab: [String: Int64] }
            let model: Model
        }
        let vocab = try JSONDecoder().decode(File.self, from: data).model.vocab
        ids = vocab.reduce(into: [:]) { table, entry in
            let scalars = entry.key.unicodeScalars
            if scalars.count == 1, let scalar = scalars.first { table[scalar] = entry.value }
        }
    }

    /// The tokens with the zero the model expects at each end. A symbol the model does not know
    /// is an error, because leaving it out would change a word without anyone noticing.
    func tokens(for phonemes: String) throws -> [Int64] {
        let middle = try phonemes.unicodeScalars.map { scalar in
            guard let id = ids[scalar] else { throw NaturalSpeechError.unknownPhoneme(String(scalar)) }
            return id
        }
        guard (1...Self.limit).contains(middle.count) else { throw NaturalSpeechError.badLength(middle.count) }
        return [0] + middle + [0]
    }

    /// Cuts at the ends of sentences, so the first one can play while the rest is made. The
    /// model sounds poor on a word or two, so a piece shorter than `shortest` joins a neighbor.
    static func sentences(in phonemes: String, shortest: Int = 20) -> [String] {
        var pieces: [String] = []
        var current = ""
        func isShort(_ piece: String) -> Bool { piece.unicodeScalars.count < shortest }
        for word in phonemes.split(separator: " ") {
            current += current.isEmpty ? word : " " + word
            guard let last = word.last, ".!?".contains(last), !isShort(current) else { continue }
            pieces.append(current)
            current = ""
        }
        if isShort(current), !current.isEmpty, let last = pieces.popLast() {
            pieces.append(last + " " + current)
        } else if !current.isEmpty {
            pieces.append(current)
        }
        return pieces
    }
}
