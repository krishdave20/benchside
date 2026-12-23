import Foundation

/// A question typed at the notebook, such as "What annealing temp worked last time?"
///
/// It only finds entries. It never says which one worked, and never answers from anything but the
/// record.
struct NotebookQuestion: Hashable, Sendable {
    /// What is looked for, once the words every question has are gone.
    let words: [String]
    /// It begins like a question or ends in a question mark.
    let isQuestion: Bool

    struct Hit: Identifiable, Hashable, Sendable {
        let entry: LogEntry
        /// Nil for a note outside a session.
        let session: Session?
        /// Values in the entry that the words name, so "annealing temp" gives the temperature and not the
        /// time next to it.
        let values: [LoggedValue]
        var id: LogEntry.ID { entry.id }
    }

    struct Answer: Hashable, Sendable {
        /// Newest first.
        let hits: [Hit]
        /// How many fit, which can be more than are listed.
        let total: Int
        /// False if no entry has all the words, and these have only some of them.
        let hasEveryWord: Bool
    }

    private static let openings: Set = ["what", "which", "when", "where", "who", "how", "did", "do", "does", "was", "were", "is", "are", "have", "has"]
    /// Words that say nothing about what was written down. "Worked" and "best" are here because the
    /// record can't tell.
    private static let empty = openings.union([
        "a", "an", "the", "i", "me", "my", "we", "our", "it", "that", "this", "to", "of", "for", "in", "on", "at", "with", "and", "or",
        "last", "latest", "recent", "time", "times", "much", "many", "long", "use", "used", "using", "work", "worked", "works", "best",
        "had", "be", "been", "there", "about", "from", "any", "ever", "again", "before", "find", "show", "tell", "get", "got",
    ])

    init(_ text: String) {
        let all = Self.split(text)
        isQuestion = text.trimmed.hasSuffix("?") || (all.count > 2 && all.first.map(Self.openings.contains) == true)
        words = all.reduce(into: []) { if !Self.empty.contains($1), !$0.contains($1) { $0.append($1) } }
    }

    /// Give the loose entries too. Those that are in a session are not counted twice.
    func answer(sessions: [Session], notes: [LogEntry], limit: Int = 10) -> Answer {
        let nothing = Answer(hits: [], total: 0, hasEveryWord: false)
        guard !words.isEmpty else { return nothing }
        var found: [(hit: Hit, count: Int)] = []
        var seen: Set<LogEntry.ID> = []
        func look(at entry: LogEntry, in session: Session?) {
            guard seen.insert(entry.id).inserted else { return }
            let own = entry.searchTexts.flatMap(Self.split)
            let around = (session?.title).map(Self.split) ?? []
            let hits = words.filter { word in own.contains { Self.fits(word, $0) } }
            // The name of the session helps, but an entry with none of the words is not an answer.
            guard !hits.isEmpty else { return }
            let count = words.count { word in hits.contains(word) || around.contains { Self.fits(word, $0) } }
            found.append((Hit(entry: entry, session: session, values: values(in: entry)), count))
        }
        for session in sessions { for entry in session.entries { look(at: entry, in: session) } }
        for note in notes { look(at: note, in: nil) }
        guard let best = found.map(\.count).max() else { return nothing }
        let hits = found.filter { $0.count == best }.map(\.hit).sorted { $0.entry.at > $1.entry.at }
        return Answer(hits: Array(hits.prefix(limit)), total: hits.count, hasEveryWord: best == words.count)
    }

    /// The values whose names have the most of the words. None if no name has any.
    private func values(in entry: LogEntry) -> [LoggedValue] {
        let counted = entry.values.map { value in
            let label = Self.split(value.label)
            return (value, words.count { word in label.contains { Self.fits(word, $0) } })
        }
        guard let best = counted.map(\.1).max(), best > 0 else { return [] }
        return counted.filter { $0.1 == best }.map(\.0)
    }

    // MARK: Words

    /// "Anneal", "annealing" and "temp" for "temperature" count as the same. A number has to be exactly
    /// the same, so 5 never finds 58.
    private static func fits(_ word: String, _ there: String) -> Bool {
        if word == there { return true }
        guard !word.contains(where: \.isNumber), !there.contains(where: \.isNumber) else { return false }
        return (word.count >= 3 && there.hasPrefix(word)) || (there.count >= 4 && word.hasPrefix(there))
    }

    private static func split(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil).lowercased()
            .split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
}

private extension LogEntry {
    var searchTexts: [String] {
        let labels = values.map(\.label)
        return switch content {
        case .note(let note): [note.text]
        case .calculation(let made): labels + [made.reagent, made.bottle?.name, made.record.kind.rawValue.spaced].compactMap(\.self)
        case .timer(let event): labels + [event.name].compactMap(\.self)
        case .step(let event):
            labels + [event.protocolName, event.step.step.name, event.step.step.notes]
                + [event.step.step.temperature == nil ? nil : "temperature", event.step.step.speed == nil ? nil : "speed"].compactMap(\.self)
        case .reading: labels
        }
    }
}

private extension String {
    /// "serialDilution" as "serial Dilution".
    var spaced: String { reduce(into: "") { $0 += ($1.isUppercase ? " " : "") + String($1) } }
}
