import Foundation

extension ProtocolStep {
    /// The name and then each sentence of the notes, word for word.
    var sentences: [String] { [name.trimmed].filter { !$0.isEmpty } + StepSentences.split(notes) }
}

enum StepSentences {
    static func split(_ text: String) -> [String] {
        var found: [String] = []
        var start = text.startIndex
        for gap in text.matches(of: /[.!?;:]\)?\s+|\s*\n\s*/) {
            let mark = text[gap.range].first
            // A colon introduces what comes next, so both stay together.
            if mark == ":" { continue }
            let end = text[gap.range].firstIndex(where: \.isWhitespace) ?? gap.range.upperBound
            // These points belong to a short word and do not end a sentence.
            if text[start..<end].contains(/(?:^|[\s(])(?:approx|e\.g|i\.e|ca|vs|no|fig|max|resp)\.$/.ignoresCase()) { continue }
            found.append(String(text[start..<end]).trimmed)
            start = gap.range.upperBound
        }
        return (found + [String(text[start...]).trimmed]).filter { !$0.isEmpty }
    }
}
