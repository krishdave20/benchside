import Foundation
import Lexicon

/// The science book, opened the first time it is needed and then kept.
enum BundledBook {
    static let shared: Reference? = (try? LabLexicon.bundled()).flatMap { try? Reference.bundled(lexicon: $0) }

    /// Only an exact name counts. A misspelling is no reason to think that the book was meant.
    @Sendable static func has(_ subject: String) -> Bool { shared?.has(subject) ?? false }
}

extension Reference {
    func has(_ subject: String) -> Bool {
        switch answer(about: subject) {
        case .found, .choose(.severalFit, _): true
        case .choose, nil: false
        }
    }
}

/// Says what the book says. Every number comes from the book, and nothing is guessed: with several
/// things to choose from, it names them and gives no numbers.
struct BookTalk {
    let book: Reference
    var text = ReferenceText()

    func answer(_ question: LookUp) -> Conversation.Reply {
        switch ReferenceLookup(question.subject, in: book) {
        case .answer(let entry): return answer(question.wanted, entry)
        case .choose(.mayBeShortName, _): return .init(Copy.text("said.book.shortName", question.subject))
        case .choose(.spelling, let entries), .matches(let entries): return choices("said.book.close", entries)
        case .choose(.severalFit, let entries):
            // "Tris base" is one page's own name, and only a nickname on the other page.
            let named = entries.filter { Reference.key($0.name) == Reference.key(question.subject) }
            if named.count == 1 { return answer(question.wanted, named[0]) }
            return choices("said.book.which", entries)
        case .cannotRead(let problem): return .init(text.problem(problem))
        case .blank, .nothing: return .init(Copy.text("reference.nothing", question.subject))
        }
    }

    private func choices(_ line: String, _ entries: [ReferenceEntry]) -> Conversation.Reply {
        .init(Copy.text(line, entries.prefix(4).map(\.name).formatted(.list(type: .or))))
    }

    private func answer(_ wanted: LookUp.Wanted?, _ entry: ReferenceEntry) -> Conversation.Reply {
        let facts = wanted.map { wanted in entry.facts.filter { wanted.kinds.contains($0.kind) }.prefix(1) } ?? entry.facts.prefix(2)
        guard !facts.isEmpty else { return .init(Copy.text("said.book.missing", entry.name)) }
        func lines(_ name: String, _ value: (ReferenceFact.Value) -> String) -> String {
            "\(name). " + facts.map { "\(text.label($0.kind)): \(value($0.value))." }.joined(separator: " ")
        }
        var notes = facts.compactMap { fact in if case .computed(let sum) = fact.value { text.varying(sum) } else { nil } }
        let spoken = ([lines(text.spokenName(entry), text.spoken)] + notes).joined(separator: " ")
        for source in facts.map({ text.source($0.source) + "." }) where !notes.contains(source) { notes.append(source) }
        return .init(([lines(entry.name, text.screen)] + notes).joined(separator: " "), spoken: spoken)
    }
}

private extension LookUp.Wanted {
    var kinds: Set<ReferenceFact.Kind> {
        switch self {
        case .molarMass: [.molarMass, .computedMass, .atomicWeight]
        case .formula: [.formula]
        case .symbol: [.symbol]
        case .atomicNumber: [.atomicNumber]
        }
    }
}
