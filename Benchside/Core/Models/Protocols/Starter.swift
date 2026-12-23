import Foundation

/// A protocol that comes with the app. It is never edited: opening one makes a copy.
struct Starter: Identifiable, Hashable, Sendable {
    /// The name of its file. Copies point back to it, so a file keeps its name once it ships.
    let id: String
    let version: Int
    /// Where the protocol comes from, shown with it.
    let source: String
    let fields: Set<LabField>
    let content: ProtocolContent

    static let fileEnding = ".starter.json"

    /// Reads one file: the usual format, plus a source, a version and fields. All three are
    /// needed, and so is at least one step. Throws `ProtocolFile.ReadError`.
    init(id: String, file data: Data) throws {
        let file = try ProtocolFile.open(data, extra: ["source", "version", "fields"])
        self.id = id
        source = try file.name("source").trimmed
        version = try file.wholeNumber("version")
        guard version > 0 else { throw file.error("version", .notPositive) }
        fields = Set(try file.names("fields").map { name in
            // A misspelled field would otherwise hide the starter from everyone.
            guard let field = LabField(rawValue: name) else { throw file.error("fields", .unknownChoice(name)) }
            return field
        })
        content = try ProtocolFile.content(file)
        guard !content.steps.isEmpty else { throw file.error("steps", .blank) }
        // The same rules as for any saved protocol, so opening one cannot fail.
        try content.check()
    }

    /// Reads every starter in a folder. A file that is refused is left out and named, so a test
    /// can fail on it before the app ships.
    static func load(from urls: [URL]) -> (starters: [Starter], refused: [String: String]) {
        var starters: [Starter] = []
        var refused: [String: String] = [:]
        for url in urls where url.lastPathComponent.hasSuffix(fileEnding) {
            let id = String(url.lastPathComponent.dropLast(fileEnding.count))
            do { starters.append(try Starter(id: id, file: Data(contentsOf: url))) } catch { refused[id] = "\(error)" }
        }
        return (starters.sorted { $0.content.name.localizedStandardCompare($1.content.name) == .orderedAscending }, refused)
    }
}
