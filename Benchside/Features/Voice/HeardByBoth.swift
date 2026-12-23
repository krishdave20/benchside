import Foundation

/// What two recognizers made of the same sound.
struct HeardByBoth: Sendable {
    enum Model: Int, Sendable { case dictation, speech }

    private var texts = [TranscriptPieces(), TranscriptPieces()]
    private var settled = [GuessSentences(), GuessSentences()]

    /// `guesses` come best first. Unsettled ones replace each other, and settled ones stay.
    mutating func add(_ guesses: [String], isSettled: Bool, to model: Model) {
        guard let first = guesses.first else { return }
        texts[model.rawValue].add(first, isSettled: isSettled)
        if isSettled { settled[model.rawValue].add(guesses) }
    }

    /// The text on screen is the dictation model's, unless it heard nothing.
    func transcript(isFinal: Bool, hasName: Bool) -> Transcript {
        let heard = texts.map(\.text).filter { !$0.isEmpty }
        guard isFinal else {
            return Transcript(text: heard.first ?? "", isFinal: false, hasName: hasName, guesses: heard)
        }
        let sentences = settled.map { $0.sentences() }
        // Turn by turn, so that neither model's unlikely guesses come before the other's best.
        let guesses = (0..<(sentences.map(\.count).max() ?? 0)).flatMap { index in
            sentences.compactMap { index < $0.count ? $0[index] : nil }
        }
        return Transcript(text: heard.first ?? "", isFinal: true, hasName: hasName, guesses: guesses)
    }
}

/// Puts a transcript together from settled pieces and the latest guess.
struct TranscriptPieces: Sendable {
    private var settled = ""
    private var guess = ""

    var text: String { (settled + guess).trimmingCharacters(in: .whitespacesAndNewlines) }

    mutating func add(_ piece: String, isSettled: Bool) {
        // Some pieces start with a space and some do not.
        let needsSpace = !settled.isEmpty && settled.last?.isWhitespace == false && piece.first?.isWhitespace == false
        let piece = needsSpace ? " " + piece : piece
        if isSettled { settled += piece }
        guess = isSettled ? "" : piece
    }
}
