import Foundation
import Observation

/// The protocols that come with the app. Opening one makes the person's own copy of it.
@MainActor @Observable final class StarterShelf {
    /// Read when the page for them is first within reach, so that they never slow the app's start.
    @ObservationIgnored private(set) lazy var starters = load()
    @ObservationIgnored private let load: () -> [Starter]

    init(_ load: @escaping @autoclosure () -> [Starter]) { self.load = load }

    static func bundled() -> StarterShelf {
        StarterShelf(Starter.load(from: Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []).starters)
    }

    /// Every field that has some, with the person's own fields at the top.
    func fields(first own: Set<LabField>) -> [LabField] {
        let filled = LabField.allCases.filter { !starters(in: $0).isEmpty }
        return filled.filter(own.contains) + filled.filter { !own.contains($0) }
    }

    func starters(in field: LabField) -> [Starter] { starters.filter { $0.fields.contains(field) } }
}
