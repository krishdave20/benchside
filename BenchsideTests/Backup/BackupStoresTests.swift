import Foundation
import SwiftData
import Testing

@testable import Benchside

/// The real files, in folders of their own.
@MainActor struct BackupStoresTests {
    @Test func everythingMovesToAnEmptyPhone() throws {
        let (old, new) = (try BackupPhone(), try BackupPhone())
        defer { old.clear(); new.clear() }
        try old.fill("Ada")
        let backup = try old.read()
        for file in ItemFile.allCases { #expect(backup.items[file.rawValue]?.isEmpty == false, "\(file)") }
        #expect(backup.timers.count == 2)
        #expect(Set(backup.settings.keys) == Set(try BackupFixtures.settings("Ada").keys))

        try new.stores.write(Backup.open(backup.file(), version: BackupFixtures.version))
        #expect(try new.read() == backup)
        #expect(BackupComparison(backup, here: try new.read()).unreadable == 0)
        // And the app's own code reads them, in the same order.
        let stocks = try ItemStore<Stock>(container: ItemFile.stocks.container(in: new.folder)).load()
        #expect(stocks.items.map(\.name) == ["Ada µ \"quoted\"", "Ada B"] && stocks.unreadable == 0)
        #expect(try TimerStore(container: TimerStore.container(in: new.folder)).load().runs.map(\.name) == ["Ada 1", "Ada 2"])
        #expect(ProfileKeeper(defaults: new.defaults).profile.name == "Ada")
        // Changes go on from there.
        let shelf = ItemKeeper(store: ItemStore<Stock>(container: try ItemFile.stocks.container(in: new.folder)))
        shelf.remove(stocks.items[0].id)
        #expect(shelf.notice == nil)
        #expect(try new.read().items["Stocks"]?.count == 1)
    }

    @Test func aRestoreReplacesAndDoesNotMix() throws {
        let phone = try BackupPhone()
        defer { phone.clear() }
        try phone.fill("Ada")
        let first = try phone.read()
        // One is changed, one deleted, one added.
        let context = ModelContext(try ItemFile.stocks.container(in: phone.folder))
        let rows = try context.fetch(FetchDescriptor<StoredItem>(sortBy: [SortDescriptor(\.created)]))
        rows[0].data = Data("{}".utf8)
        context.delete(rows[1])
        context.insert(StoredItem(id: UUID(), created: .now, data: Data("{}".utf8)))
        try context.save()
        try phone.fill("Bob")
        #expect(try phone.read() != first)
        try phone.stores.write(first)
        #expect(try phone.read() == first)
        try phone.stores.write(first)
        #expect(try phone.read() == first, "Twice is the same as once.")
    }

    @Test func aSettingThatWasNeverChangedGoesBackToNormal() throws {
        let phone = try BackupPhone()
        defer { phone.clear() }
        let fresh = try phone.read()
        try phone.fill("Ada")
        phone.defaults.set("mine", forKey: "backup.lastSaved")
        try phone.stores.write(fresh)
        #expect(try phone.read() == fresh)
        #expect(phone.defaults.string(forKey: "backup.lastSaved") == "mine", "Not part of a backup.")
    }

    /// From before the app had bottles or a certain setting.
    @Test func whatAnOldBackupDoesNotKnowStays() throws {
        let phone = try BackupPhone()
        defer { phone.clear() }
        try phone.fill("Ada")
        var old = Backup(app: "0.1", made: .now)
        old.items["Notes"] = []
        old.settings = ["paperStyle": .text("dots"), "from.the.future": .text("x")]
        old.settingsLookedFor = ["paperStyle", "note.draft"]
        try phone.stores.write(old)
        let now = try phone.read()
        #expect(now.items["Notes"]?.isEmpty == true && now.items["Stocks"]?.count == 2)
        #expect(now.settings["paperStyle"] == .text("dots") && now.settings["note.draft"] == nil)
        #expect(now.settings["day.plan"] != nil)
        #expect(phone.defaults.object(forKey: "from.the.future") == nil, "A name the app does not know is not written.")
        let line = BackupComparison(old, here: now).lines.first { $0.id == "Stocks" }
        #expect(line == .init(id: "Stocks", inFile: nil, here: 2))
    }

    /// The app leaves these in the file for a later version, so the backup takes them along.
    @Test func thingsTheAppCannotReadAreKept() throws {
        let (old, new) = (try BackupPhone(), try BackupPhone())
        defer { old.clear(); new.clear() }
        let context = ModelContext(try ItemFile.sessions.container(in: old.folder))
        context.insert(StoredItem(id: UUID(), created: ProtocolFixtures.start, data: Data([0xFF, 0xFE])))
        try context.save()
        let backup = try old.read()
        try new.stores.write(Backup.open(backup.file(), version: BackupFixtures.version))
        #expect(try new.read() == backup)
        #expect(BackupComparison(backup, here: backup).unreadable == 1)
    }

    @Test func aFileThatCannotBeReadMeansNoBackup() throws {
        let phone = try BackupPhone()
        defer { phone.clear() }
        try Data("not a database, only words that are long enough to be sure of it".utf8)
            .write(to: phone.folder.appending(path: "Topics.store"))
        #expect(throws: (any Error).self) { try phone.read() }
    }
}
