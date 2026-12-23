import Foundation

/// Steps typed or pasted as text. Plain text and Markdown both work. No line is ever dropped: each
/// one ends up in the name, a step, a step's notes or the materials.
struct ProtocolDraft: Hashable, Sendable {
    /// The first heading, if it comes before the steps.
    var name: String?
    var steps: [DraftStep] = []
    /// A list of what to get, if one came before the steps.
    private(set) var materials: MaterialsList?

    init(_ text: String) {
        let found = ProtocolSplitter.split(text)
        (name, steps, materials) = (found.name, found.steps, found.materials)
    }

    var unclearSteps: Int { steps.filter(\.isUnclear).count }

    /// True if a step names another by a number that is different here, as in "Repeat step 3".
    var hasMovedReferences: Bool {
        steps.contains { $0.name.contains(/\bsteps?\s+\d/.ignoresCase()) || $0.notes.contains(/\bsteps?\s+\d/.ignoresCase()) }
            && steps.enumerated().contains { $1.label != nil && $1.label != String($0 + 1) }
    }

    func content(named name: String) -> ProtocolContent {
        let notes = materials.flatMap { $0.areNotes ? $0.text : nil } ?? ""
        return ProtocolContent(name: name.trimmed, notes: notes, steps: steps.map(\.step))
    }

    // MARK: Materials

    /// For a list that was steps after all.
    mutating func makeMaterialsSteps() {
        guard var list = materials, list.areNotes else { return }
        var added = list.items
        added[0].notes = [list.heading, added[0].notes].filter { !$0.isEmpty }.joined(separator: "\n")
        steps.insert(contentsOf: added, at: 0)
        list.areNotes = false
        materials = list
    }

    /// Takes the same lines out of the steps again, with any that were removed left out.
    mutating func makeMaterialsNotes() {
        guard var list = materials, !list.areNotes else { return }
        let ids = Set(list.items.map(\.id))
        list.items = steps.filter { ids.contains($0.id) }.map { item in
            var item = item
            item.notes = item.notes.split(separator: "\n").filter { $0 != list.heading }.joined(separator: "\n")
            return item
        }
        steps.removeAll { ids.contains($0.id) }
        list.areNotes = true
        materials = list.items.isEmpty ? nil : list
    }
}

/// A materials list from the start of a protocol. It is kept as notes, unless the person says it
/// belongs to the steps.
struct MaterialsList: Hashable, Sendable {
    let heading: String
    /// Never empty.
    var items: [DraftStep]
    var areNotes = true

    var text: String {
        ([heading] + items.flatMap { [$0.name, $0.notes] }).filter { !$0.isEmpty }.joined(separator: "\n")
    }
}
