/// "Nope, do this instead": a new request that starts by turning down what just happened.
enum Instead {
    private static let refusals: Set = ["no", "nope", "nah", "oops", "whoops", "sorry", "wait", "actually"]
    /// What may stand between the "no" and the request, longest first.
    private static let openings = [
        ["do", "this", "instead"], ["do", "that", "instead"], ["i", "wanted", "to"], ["i", "meant", "to"], ["my", "bad"], ["do", "this"],
        ["do", "that"], ["i", "meant"], ["i", "mean"], ["i", "said"], ["instead"], ["just"], ["oh"], ["um"], ["uh"], ["please"], ["and"],
    ]

    /// "Wait no ten" is "no ten". What people say while they think is left out only right before the "no".
    static func withoutPause(_ text: String) -> String {
        let utterance = Utterance(text)
        let start = utterance.words.prefix { ["wait", "oh", "um", "uh", "er", "actually", "sorry", "hold", "on", "okay", "ok", ","].contains($0) }.count
        guard start > 0, start < utterance.words.count, ["no", "nope", "nah"].contains(utterance.words[start]) else { return text }
        return utterance.text(from: start)
    }

    /// The request without the "no" in front. Nil if there is no such "no", or nothing after it.
    static func request(in text: String) -> String? {
        let utterance = Utterance(text)
        let words = utterance.words
        var start = 0
        while start < words.count, refusals.contains(words[start]) { start += 1 }
        guard start > 0 else { return nil }
        while let opening = openings.first(where: { words[start...].starts(with: $0) }) { start += opening.count }
        guard start < words.count else { return nil }
        var rest = utterance.text(from: start)
        // "Set a five minute timer instead."
        if words.last == "instead", start < words.count - 1 {
            rest = rest.split(separator: " ").dropLast().joined(separator: " ")
        }
        return rest
    }
}
