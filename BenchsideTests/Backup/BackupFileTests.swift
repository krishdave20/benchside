import Foundation
import Testing

@testable import Benchside

/// The file: what goes in comes out, and anything else is turned down as a whole.
@MainActor struct BackupFileTests {
    private let version = BackupFixtures.version

    private func example() throws -> Backup {
        var backup = Backup(app: version, made: ProtocolFixtures.at(0.25))
        for file in ItemFile.allCases {
            backup.items[file.rawValue] = try BackupFixtures.items(file, "Ada").map { .init(id: $0.id, created: ProtocolFixtures.at(1.5), data: $0.data) }
        }
        backup.timers = [.init(id: UUID(), created: nil, data: Data("{}".utf8))]
        backup.settings = try BackupFixtures.settings("Ada")
        backup.settingsLookedFor = SavedSettings.backedUp.sorted()
        return backup
    }

    private func problem(_ file: Data, version: String? = nil) -> Backup.Problem? {
        do { _ = try Backup.open(file, version: version ?? self.version); return nil } catch { return error }
    }

    @Test func everythingComesBackTheSame() throws {
        let backup = try example()
        #expect(try Backup.open(backup.file(), version: version) == backup)
        let empty = Backup(app: version, made: .now)
        #expect(empty.isEmpty && !backup.isEmpty)
        #expect(try Backup.open(empty.file(), version: version) == empty)
    }

    /// A row the app couldn't read may hold anything.
    @Test func bytesThatAreNotTextComeBackToo() throws {
        var backup = Backup(app: version, made: .now)
        for data in [Data([0xFF, 0x00, 0xC3]), Data(), Data([0xEF, 0xBB, 0xBF, 0x7B]), Data("\r\n\u{2028}".utf8)] {
            backup.items["Notes"] = [.init(id: UUID(), created: nil, data: data)]
            #expect(try Backup.open(backup.file(), version: version) == backup)
        }
    }

    @Test func settingsKeepTheirType() throws {
        let values: [SettingValue] = [.flag(true), .flag(false), .whole(1), .whole(0), .decimal(0.1), .decimal(2), .text("1"), .list([]), .date(ProtocolFixtures.at(0.1)), .data(Data([1]))]
        for value in values {
            #expect(SettingValue(value.object) == value)
            #expect(try JSONDecoder().decode(SettingValue.self, from: JSONEncoder().encode(value)) == value)
        }
        #expect(SettingValue([1, 2]) == nil)
    }

    // MARK: Files that are turned down

    @Test func aFileCutShortAnywhereIsTurnedDown() throws {
        let file = try example().file()
        for length in stride(from: 0, to: file.count, by: max(1, file.count / 200)) { #expect(problem(file.prefix(length)) != nil, "\(length)") }
        #expect(problem(file.dropLast()) == .damaged)
        #expect(problem(file + Data("\n".utf8)) == .damaged)
    }

    @Test func oneChangedByteIsNoticed() throws {
        let file = try example().file()
        for place in stride(from: 0, to: file.count, by: max(1, file.count / 200)) {
            var changed = file
            changed[changed.startIndex + place] ^= 0x01
            #expect(problem(changed) != nil, "\(place)")
        }
    }

    @Test func otherFilesAreNotBackups() {
        for text in ["", "\n", "Mix\nWait 5 min", "{}\n{}", #"{"name":"Tea"}"#, String(repeating: "a", count: 5000) + "\n"] {
            #expect(problem(Data(text.utf8)) == .notABackup, "\(text.prefix(20))")
        }
    }

    @Test func aNewerFileIsTurnedDown() throws {
        // A later layout. Its body may be anything, so the number alone has to do.
        #expect(problem(Data("{\"erlenBackup\":2,\"sha256\":\"?\"}\nwho knows".utf8)) == .newer)
        var backup = try example()
        backup.app = "0.2"
        #expect(try problem(backup.file()) == .newer)
        #expect(try problem(backup.file(), version: "0.2") == nil)
        #expect(try problem(backup.file(), version: "0.10") == nil, "0.10 comes after 0.2.")
        backup.app = version
        backup.items["Kites"] = []
        #expect(try problem(backup.file()) == .newer)
    }

    @Test func twoThingsWithOneNameAreDamage() throws {
        var backup = Backup(app: version, made: .now)
        let row = Backup.Row(id: UUID(), created: nil, data: Data("{}".utf8))
        backup.timers = [row, row]
        #expect(try problem(backup.file()) == .damaged)
    }

    // MARK: Older files

    /// A backup as format 1 wrote it. It stays as it is, so a change that would turn down somebody's old
    /// backup fails here.
    private static let old = #"{"erlenBackup":1,"sha256":"19362dca9f864a35fe54703e64e59f0e3a7d56176d5377372c81c1054c58be4d"}"# + "\n" + #"{"app":"0.1.9","items":{"Notes":[{"created":800000000.5,"id":"6E1B0C52-0000-4000-8000-000000000001","json":"{\"id\":\"6E1B0C52-0000-4000-8000-000000000001\",\"at\":800000000,\"content\":{\"note\":{\"_0\":{\"text\":\"Order tips\",\"tags\":[\"toDo\"]}}},\"earlier\":[]}"}],"Stocks":[{"bytes":"e30=","created":800000001,"id":"6E1B0C52-0000-4000-8000-000000000002"}]},"made":800000100,"settings":{"jokesOff":{"flag":{"_0":true}},"note.draft":{"text":{"_0":"half a sent"}}},"settingsLookedFor":["jokesOff","note.draft"],"timers":[]}"#

    @Test func anOldBackupStillOpens() throws {
        let backup = try Backup.open(Data(Self.old.utf8), version: version)
        #expect(backup.app == "0.1.9" && backup.made == ProtocolFixtures.at(100))
        let note = try #require(backup.items["Notes"]?.first)
        #expect(note.created == ProtocolFixtures.at(0.5))
        #expect(try JSONDecoder().decode(LogEntry.self, from: note.data).note == Note("Order tips", tags: [.toDo]))
        #expect(backup.items["Stocks"]?.first?.data == Data("{}".utf8))
        #expect(backup.settings == ["jokesOff": .flag(true), "note.draft": .text("half a sent")])
        let comparison = BackupComparison(backup, here: Backup(app: version, made: .now))
        #expect(comparison.unreadable == 1)
        #expect(comparison.lines == [.init(id: "Stocks", inFile: 1, here: 0), .init(id: "Notes", inFile: 1, here: 0)])
    }
}
