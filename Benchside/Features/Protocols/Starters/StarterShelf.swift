import Foundation
import Observation

/// The protocols that come with the app, and which of them the person has hidden.
@MainActor @Observable final class StarterShelf {
    /// Where the hidden ones are kept. Changing it would bring them all back.
    static let key = "starters.hidden"
    static let guideKey = "guide.hidden"

    let starters: [Starter]
    /// Common protocols by field, without steps.
    let guide: ProtocolGuide
    private(set) var isGuideHidden: Bool
    private(set) var hidden: Set<String>
    private let defaults: UserDefaults

    init(_ starters: [Starter], guide: ProtocolGuide = .empty, defaults: UserDefaults = .standard) {
        self.starters = starters
        self.guide = guide
        isGuideHidden = defaults.bool(forKey: Self.guideKey)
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

    // MARK: The guide

    /// False if it is hidden, or if there is nothing in it.
    var showsGuide: Bool { !isGuideHidden && !guide.entries.isEmpty }

    func setGuideHidden(_ isHidden: Bool) {
        isGuideHidden = isHidden
        defaults.set(isHidden, forKey: Self.guideKey)
    }

    /// Those of the fields that have something to show for a search, in the usual order.
    func guideFields(for fields: Set<LabField>, matching search: String = "") -> [LabField] {
        LabField.allCases.filter { fields.contains($0) && !guide.entries(in: $0, matching: search).isEmpty }
    }

    private func all(for fields: Set<LabField>) -> [Starter] { starters.filter { !$0.fields.isDisjoint(with: fields) } }

    private func save(_ ids: Set<String>) {
        hidden = ids
        defaults.set(ids.sorted(), forKey: Self.key)
    }
}
