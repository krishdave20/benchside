import Foundation

/// What a line from a brain dump can become. The line itself always stays in the dump.
enum LineKind: String, CaseIterable, Sendable {
    case toDo, question, idea, note

    var tags: Set<Note.Tag> {
        switch self {
        case .toDo: [.toDo]
        case .question: [.question]
        case .idea: [.idea]
        case .note: []
        }
    }

    init(_ note: Note) {
        self = if note.tags.contains(.toDo) { .toDo } else if note.tags.contains(.question) { .question }
            else if note.tags.contains(.idea) { .idea } else { .note }
    }
}

enum BrainDump {
    /// The parts to sort, in order, each in its exact words. Someone who typed line by line gets their
    /// lines. Words in one long stretch, as when spoken, are taken a sentence at a time.
    static func lines(_ text: String) -> [String] {
        let typed = text.split(whereSeparator: \.isNewline).map { String($0).trimmed }.filter { !$0.isEmpty }
        guard typed.count == 1, let only = typed.first else { return unique(typed) }
        var sentences: [String] = []
        only.enumerateSubstrings(in: only.startIndex..., options: .bySentences) { sentence, _, _, _ in
            if let sentence = sentence?.nilIfBlank { sentences.append(sentence) }
        }
        return unique(sentences.isEmpty ? typed : sentences)
    }

    /// The same line twice is one thing to sort.
    private static func unique(_ lines: [String]) -> [String] {
        var seen: Set<String> = []
        return lines.filter { seen.insert($0).inserted }
    }
}
