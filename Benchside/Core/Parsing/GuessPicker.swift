/// Chooses between several guesses at the same sound.
///
/// A recognizer ranks its guesses by how likely the words are in everyday English, where
/// "how much gone" and "how much kan" are both odd. The parser knows which one makes sense.
extension IntentParser {
    struct Pick: Equatable {
        let text: String
        /// Another guess makes just as much sense and means something else, such as a different
        /// number. Then only a yes may go ahead.
        let isContested: Bool
    }

    /// `guesses` come best first. The first one wins unless a later one is clearly better
    /// understood. Nil if there are none.
    func pick(from guesses: [String]) -> Pick? {
        guard let first = guesses.first else { return nil }
        let read = guesses.map { (text: $0, parsed: parse($0)) }
        // Yes, no and corrections are short, so another guess can easily turn one into the
        // other. The recognizer's own order stands for those.
        if case .command = read[0].parsed.intent { return Pick(text: first, isContested: false) }
        let ranks = read.map { rank($0.parsed) }
        guard let best = ranks.max(), let index = ranks.firstIndex(of: best) else { return nil }
        guard best > 0 else {
            // A bare "fifteen" answers a question but is not a request, so it is judged by its
            // numbers. If another guess says "fifty", that has to be asked about.
            return Pick(text: first, isContested: guesses.contains { numbers(in: $0) != numbers(in: first) })
        }
        let isContested = read.indices.contains { ranks[$0] == best && !isSame(read[$0].parsed.intent, read[index].parsed.intent) }
        return Pick(text: read[index].text, isContested: isContested)
    }

    /// Two wordings of a note, or two spellings of a timer's name, are not worth a question.
    private func isSame(_ a: Intent, _ b: Intent) -> Bool {
        switch (a, b) {
        case (.note, .note), (.timeLeft, .timeLeft): true
        case (.startNamedTimer(_, let first), .startNamedTimer(_, let second)): first == second
        default: a == b
        }
    }

    private func numbers(in text: String) -> [String] {
        withDigits(text).split { !$0.isNumber && $0 != "." }.map { $0.trimmingPrefix(".") }.map(String.init)
            .filter { !$0.isEmpty }
    }

    /// How well a guess was understood: 0 not at all, up to 5 for a complete request.
    private func rank(_ parsed: ParsedIntent) -> Int {
        switch parsed.intent {
        case .unrecognized, .command: 0
        case .calculate(let request):
            (request.inputs != nil ? 3 : 1) + (parsed.confidence == .high ? 2 : parsed.confidence == .medium ? 1 : 0)
        default: parsed.confidence == .high ? 5 : parsed.confidence == .medium ? 3 : 1
        }
    }
}
