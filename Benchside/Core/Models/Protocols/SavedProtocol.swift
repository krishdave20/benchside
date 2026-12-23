import Foundation

/// A protocol in the library. The star is kept out of `BenchProtocol`, so that adding one is
/// not a new version.
struct SavedProtocol: Identifiable, Hashable, Codable, Sendable {
    var bench: BenchProtocol
    var isFavorite = false
    /// Set if this began as a starter. Optional, so protocols saved before there were starters
    /// still read.
    var origin: Origin?
    /// Set if this is the person's version of something in the guide. Optional for the same reason.
    var guide: GuideLink?

    /// The starter as it was when this copy was made. It is kept whole, so the original can be
    /// restored even if a later version of the app changes or drops the starter.
    struct Origin: Hashable, Codable, Sendable {
        let starter: String
        let version: Int
        let source: String
        let content: ProtocolContent
    }

    /// True if this began as a starter and no longer says the same.
    var differsFromOrigin: Bool { origin.map { $0.content != content } ?? false }

    var id: UUID { bench.id }
    var content: ProtocolContent { bench.content }

    func matches(_ search: String) -> Bool { content.matches(search) }
}

extension ProtocolContent {
    /// True if every word is somewhere in the name, the notes or the steps.
    func matches(_ search: String) -> Bool {
        let places = [name, notes] + steps.flatMap { [$0.name, $0.notes] }
        return search.split(whereSeparator: \.isWhitespace).allSatisfy { word in
            // Ignores capitals and accents, by the rules of the phone's language.
            places.contains { $0.localizedStandardContains(word) }
        }
    }
}

extension [SavedProtocol] {
    /// By name, as Finder sorts: "Step 2" before "Step 10".
    var byName: [SavedProtocol] {
        sorted { $0.content.name.localizedStandardCompare($1.content.name) == .orderedAscending }
    }

    /// A name for a copy that nothing here has yet. `format` turns a count into a name.
    func freeName(_ format: (Int) -> String) -> String {
        let taken = Set(map { $0.content.name.lowercased() })
        var count = 1
        while taken.contains(format(count).lowercased()) { count += 1 }
        return format(count)
    }
}
