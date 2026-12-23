import Foundation

/// What someone wants to know from the science book.
struct LookUp: Hashable, Sendable {
    enum Wanted: String, Hashable, Sendable, CaseIterable {
        case molarMass, formula, symbol, atomicNumber
    }

    let subject: String
    /// Nil for "what is EDTA", which asks for whatever the book says first.
    let wanted: Wanted?
}

/// "What's the molecular weight of EDTA?" and "what is a millimole?".
struct LookUpRules: Sendable {
    /// Whether the book has something with exactly this name. "What is" starts many questions that
    /// are not for the book, so those are left alone.
    let isInBook: @Sendable (String) -> Bool

    private static let names: [(String, LookUp.Wanted)] = [
        ("molecular weight", .molarMass), ("molecular mass", .molarMass), ("molar mass", .molarMass),
        ("formula weight", .molarMass), ("atomic weight", .molarMass), ("atomic mass", .molarMass),
        ("chemical formula", .formula), ("molecular formula", .formula), ("formula", .formula),
        ("chemical symbol", .symbol), ("symbol", .symbol), ("atomic number", .atomicNumber),
    ]
    private static let openings = [
        "what is the", "what's the", "whats the", "tell me the", "give me the", "look up the", "do you know the", "find the", "the", "",
    ]
    private static let general = [
        "what is", "what's", "whats", "what are", "look up", "define", "tell me about", "what does the book say about",
    ]

    /// Asks for one fact by name, so it is a question for the book even if the book lacks the answer.
    func fact(_ utterance: Utterance) -> Utterance.Result? {
        for opening in Self.openings {
            for (name, wanted) in Self.names {
                for link in ["of", "for"] {
                    let phrase = opening.isEmpty ? "\(name) \(link)" : "\(opening) \(name) \(link)"
                    guard utterance.starts(with: phrase), let subject = subject(utterance, after: phrase) else { continue }
                    return (.lookUp(LookUp(subject: subject, wanted: wanted)), [])
                }
            }
        }
        return nil
    }

    func general(_ utterance: Utterance) -> Utterance.Result? {
        for opening in Self.general {
            guard utterance.starts(with: opening), let subject = subject(utterance, after: opening), isInBook(subject) else { continue }
            return (.lookUp(LookUp(subject: subject, wanted: nil)), [])
        }
        return nil
    }

    /// As it was written, because capitals matter in a formula.
    private func subject(_ utterance: Utterance, after phrase: String) -> String? {
        var tokens = utterance.trimmed.dropFirst(phrase.split(separator: " ").count)
        if tokens.count > 1, let first = tokens.first, ["a", "an", "the"].contains(first.word) { tokens = tokens.dropFirst() }
        guard let first = tokens.first, let last = tokens.last else { return nil }
        let text = utterance.transcript[first.range.lowerBound..<last.range.upperBound]
        let subject = String(text).trimmingCharacters(in: ["?", "!", ".", ",", " "])
        return subject.isEmpty ? nil : subject
    }
}
