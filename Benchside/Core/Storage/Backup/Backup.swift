import CryptoKit
import Foundation

/// Everything a person made in the app, as it goes into one file.
///
/// Each saved thing is copied as the exact text in its own file, whether or not this version can read
/// it. So nothing gets lost on the way, and the models can change without this having to.
struct Backup: Codable, Equatable, Sendable {
    /// Goes up only if the file itself is laid out differently. A new kind of thing needs no new number.
    static let format = 1

    /// One saved thing.
    struct Row: Equatable, Sendable {
        var id: UUID
        /// Things are listed in the order they were made. Timers have none, and keep the order of the rows.
        var created: Date?
        var data: Data
    }

    enum Problem: Error, Equatable {
        /// Some other kind of file.
        case notABackup
        /// It was cut short or changed since it was saved.
        case damaged
        /// Made by a later version, which may keep things this one doesn't know.
        case newer
    }

    /// The version of the app that made it.
    var app: String
    var made: Date
    /// By the name of the file they come from, as in `ItemFile`.
    var items: [String: [Row]] = [:]
    var timers: [Row] = []
    var settings: [String: SettingValue] = [:]
    /// Every setting that was looked for. One that is in here and not in `settings` was never changed.
    var settingsLookedFor: [String] = []

    /// True if there is nothing in it but settings.
    var isEmpty: Bool { timers.isEmpty && items.values.allSatisfy(\.isEmpty) }
}

// MARK: The file

/// The file has two parts. The first line says what it is and holds a checksum. The rest is the
/// backup as JSON, which any text editor can open.
extension Backup {
    private struct Label: Codable {
        var erlenBackup: Int
        var sha256: String
    }

    func file() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let body = try encoder.encode(self)
        let label = try encoder.encode(Label(erlenBackup: Self.format, sha256: Self.checksum(body)))
        return label + Data("\n".utf8) + body
    }

    /// Reads and checks the whole file. It either gives everything in it or an error, never a part.
    /// `version` is the version of this app.
    static func open(_ file: Data, version: String) throws(Problem) -> Backup {
        // The label is short, so there is no need to look through a film somebody picked by mistake.
        guard let end = file.prefix(1000).firstIndex(of: 0x0A),
            let label = try? JSONDecoder().decode(Label.self, from: Data(file[..<end])) else { throw .notABackup }
        guard label.erlenBackup <= format else { throw .newer }
        let body = Data(file[file.index(after: end)...])
        guard label.erlenBackup >= 1, checksum(body) == label.sha256,
            let backup = try? JSONDecoder().decode(Backup.self, from: body) else { throw .damaged }
        guard backup.app.compare(version, options: .numeric) != .orderedDescending,
            backup.items.keys.allSatisfy({ ItemFile(rawValue: $0) != nil }) else { throw .newer }
        for rows in Array(backup.items.values) + [backup.timers] where Set(rows.map(\.id)).count != rows.count { throw .damaged }
        return backup
    }

    private static func checksum(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

/// Saved things are JSON already, so they go in as text. Anything else goes in as bytes.
extension Backup.Row: Codable {
    private enum CodingKeys: String, CodingKey { case id, created, json, bytes }

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        created = try values.decodeIfPresent(Date.self, forKey: .created)
        if let json = try values.decodeIfPresent(String.self, forKey: .json) {
            data = Data(json.utf8)
        } else {
            data = try values.decode(Data.self, forKey: .bytes)
        }
    }

    func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id)
        try values.encodeIfPresent(created, forKey: .created)
        if let json = String(data: data, encoding: .utf8), Data(json.utf8) == data {
            try values.encode(json, forKey: .json)
        } else {
            try values.encode(data, forKey: .bytes)
        }
    }
}
