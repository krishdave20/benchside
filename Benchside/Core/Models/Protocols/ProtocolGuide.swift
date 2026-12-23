import Foundation

/// A protocol that people in a field commonly use: what it is for, and where it usually comes from.
/// It never says how to do it. The steps come from the person's own lab.
struct GuideEntry: Identifiable, Hashable, Sendable {
    /// What one field uses it for. Two fields can use the same protocol for different things.
    struct Use: Hashable, Sendable {
        let field: LabField
        let purpose: String
        let source: String
    }

    let name: String
    let uses: [Use]

    /// Saved protocols point to it, so a name stays as it is once it has shipped.
    var id: String { name }
    var fields: [LabField] { uses.map(\.field) }
    /// Without repeats, since two fields often name the same book.
    var sources: [String] { uses.map(\.source).reduce(into: []) { if !$0.contains($1) { $0.append($1) } } }

    /// What it is for in one field, or in the first one that lists it.
    func purpose(in field: LabField) -> String { (uses.first { $0.field == field } ?? uses.first)?.purpose ?? "" }

    /// True if every word is somewhere in the name, a purpose or a source.
    func matches(_ search: String) -> Bool {
        let places = [name] + uses.flatMap { [$0.purpose, $0.source] }
        return search.split(whereSeparator: \.isWhitespace).allSatisfy { word in
            places.contains { $0.localizedStandardContains(word) }
        }
    }
}

/// The list of common protocols by field, from a file that comes with the app.
struct ProtocolGuide: Sendable {
    enum Problem: Error, Hashable {
        case blank(row: Int)
        case unknownField(String)
        case listedTwice(String)
    }

    let entries: [GuideEntry]

    static let empty = ProtocolGuide(entries: [])

    private init(entries: [GuideEntry]) { self.entries = entries }

    /// One row for each field, as in the list this came from. Rows with one name become one entry.
    private struct Row: Decodable {
        let field: String
        let name: String
        let purpose: String
        let source: String
    }

    init(file data: Data) throws {
        var order: [String] = []
        var uses: [String: [GuideEntry.Use]] = [:]
        for (index, row) in try JSONDecoder().decode([Row].self, from: data).enumerated() {
            guard ![row.name, row.purpose, row.source].contains(where: \.isBlank) else { throw Problem.blank(row: index + 1) }
            // A misspelled field would otherwise hide the row from everyone.
            guard let field = LabField(rawValue: row.field) else { throw Problem.unknownField(row.field) }
            if uses[row.name] == nil { order.append(row.name) }
            guard uses[row.name]?.contains(where: { $0.field == field }) != true else { throw Problem.listedTwice(row.name) }
            uses[row.name, default: []].append(.init(field: field, purpose: row.purpose, source: row.source))
        }
        entries = order.map { GuideEntry(name: $0, uses: uses[$0] ?? []) }
    }

    /// Empty if the file cannot be read. A test makes sure that the one that ships can be.
    static func bundled(in bundle: Bundle = .main) -> ProtocolGuide {
        guard let url = bundle.url(forResource: "protocol-guide", withExtension: "json"),
            let data = try? Data(contentsOf: url), let guide = try? ProtocolGuide(file: data)
        else { return .empty }
        return guide
    }

    subscript(id: GuideEntry.ID) -> GuideEntry? { entries.first { $0.id == id } }

    /// In the order of the list. A blank search finds them all.
    func entries(in field: LabField, matching search: String = "") -> [GuideEntry] {
        entries.filter { $0.fields.contains(field) && $0.matches(search) }
    }
}

/// Which row of the guide a saved protocol is the person's own version of.
struct GuideLink: Hashable, Codable, Sendable {
    let entry: GuideEntry.ID
    let fields: [LabField]
    /// Filled in from the guide, and the person's to change.
    var source: String
}
