import Foundation
import Observation

/// The protocols that come with the app, and which of them the person has hidden.
@MainActor @Observable final class StarterShelf {
    /// Where the hidden ones are kept. Changing it would bring them all back.
    static let key = "starters.hidden"

    let starters: [Starter]
    private(set) var hidden: Set<String>
    private let defaults: UserDefaults

    init(_ starters: [Starter], defaults: UserDefaults = .standard) {
        self.starters = starters
        self.defaults = defaults
        hidden = Set(defaults.stringArray(forKey: Self.key) ?? [])
    }

    /// The ones to offer. One that was opened is with the person's own protocols instead, and
    /// comes back here if they delete it. With no fields chosen there are none.
    func offered(for fields: Set<LabField>, beside library: [SavedProtocol]) -> [Starter] {
        let opened = Set(library.compactMap(\.origin?.starter))
        return all(for: fields).filter { !hidden.contains($0.id) && !opened.contains($0.id) }
    }

    /// True if there is something here to bring back.
    func hasHidden(for fields: Set<LabField>) -> Bool { all(for: fields).contains { hidden.contains($0.id) } }

    func hide(_ ids: [Starter.ID]) { save(hidden.union(ids)) }
    func showAll(for fields: Set<LabField>) { save(hidden.subtracting(all(for: fields).map(\.id))) }

    private func all(for fields: Set<LabField>) -> [Starter] { starters.filter { !$0.fields.isDisjoint(with: fields) } }

    private func save(_ ids: Set<String>) {
        hidden = ids
        defaults.set(ids.sorted(), forKey: Self.key)
    }
}
