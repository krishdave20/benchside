/// Questions for a PI, and brain dumps. The words are kept exactly as they were heard, and nothing
/// inside them is ever acted on: "ask my PI if 30 minutes is enough" is not a timer.
enum JotRules {
    private static let people: Set = [
        "pi", "pie", "advisor", "adviser", "mentor", "supervisor", "boss", "professor", "prof",
    ]
    /// What comes before "my PI". Longer ones first.
    private static let asking = [
        "remind me to ask", "don't let me forget to ask", "i need to ask", "i have to ask", "i should ask", "i want to ask",
        "remember to ask", "note to ask", "ask",
    ]
    private static let questionFor = [
        "i have a question for", "i've got a question for", "add a question for", "new question for", "save a question for",
        "write down a question for", "a question for", "question for", "another question for",
    ]
    private static let reading = [
        "what do i need to ask", "what do i have to ask", "what did i want to ask", "what should i ask", "what do i want to ask",
        "what are my questions for", "what are the questions for", "read me my questions for", "read my questions for",
        "read the questions for", "what questions do i have for", "do i have questions for", "do i have any questions for",
        "any questions for",
    ]
    private static let readingAll = ["what are my questions", "read my questions", "read me my questions", "what questions do i have"]
    private static let dumps = [
        "start a brain dump", "start a braindump", "new brain dump", "new braindump", "do a brain dump", "i need a brain dump",
        "i need to brain dump", "time for a brain dump", "let me brain dump", "brain dump", "braindump",
    ]

    static func parse(_ utterance: Utterance) -> Utterance.Result? {
        let words = utterance.words
        let end = utterance.trimmed.count
        if readingAll.contains(where: { $0.split(separator: " ").map(String.init) == Array(words.prefix(end)) }) { return (.readQuestions, []) }
        for opening in reading {
            guard let next = afterPerson(opening, utterance) else { continue }
            return next >= end ? (.readQuestions, []) : nil
        }
        for opening in asking + questionFor {
            guard let next = afterPerson(opening, utterance) else { continue }
            return (.jot(.question, utterance.text(from: next)), [])
        }
        if let dump = dumps.first(where: utterance.starts) {
            var next = length(dump)
            // "Brain dump about today" keeps "about today". Only "that" and "this" belong to the opening.
            if next < words.count, ["that", "this"].contains(words[next]), next + 1 == end { next += 1 }
            return (.jot(.dump, next >= end ? "" : utterance.text(from: next)), [])
        }
        return nil
    }

    private static func length(_ phrase: String) -> Int { phrase.split(separator: " ").count }

    /// The first word after "ask my PI". Nil if the sentence starts some other way.
    private static func afterPerson(_ opening: String, _ utterance: Utterance) -> Int? {
        guard utterance.starts(with: opening) else { return nil }
        let words = utterance.words
        let start = length(opening)
        guard start + 1 < words.count, ["my", "the", "our"].contains(words[start]) else { return nil }
        if people.contains(words[start + 1]) { return start + 2 }
        // "P.I." and "P I".
        let letters = words[(start + 1)...].prefix(4).map { $0.filter(\.isLetter) }
        if letters.first == "pi" { return start + 2 }
        guard letters.first == "p", let second = letters.dropFirst().firstIndex(where: { !$0.isEmpty }), letters[second] == "i" else { return nil }
        var next = start + 1 + second + 1
        if next < words.count, words[next] == "." { next += 1 }
        return next
    }
}
