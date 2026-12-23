import Foundation

/// What the page shows for the words in the box. Kept apart from the view, so it can be tested.
enum ReferenceLookup: Hashable {
    case blank
    case answer(ReferenceEntry)
    case choose(ReferenceAnswer.Reason, [ReferenceEntry])
    /// Things that start like the words so far.
    case matches([ReferenceEntry])
    case cannotRead(ChemicalFormula.Problem)
    case nothing

    init(_ text: String, in book: Reference) {
        guard let text = text.nilIfBlank else { self = .blank; return }
        switch book.answer(about: text) {
        case .found(let entry)?: self = .answer(entry)
        case .choose(.spelling, let close)?:
            // Someone halfway through a word has not misspelled it.
            let started = book.search(text)
            self = started.isEmpty || started == close ? .choose(.spelling, close) : .matches(started)
        case .choose(let reason, let entries)?: self = .choose(reason, entries)
        case nil:
            let started = book.isBrokenFormula(text.trimmed) ? [] : book.search(text)
            if !started.isEmpty { self = .matches(started) }
            else if let problem = book.problem(with: text) { self = .cannotRead(problem) }
            else { self = .nothing }
        }
    }
}
