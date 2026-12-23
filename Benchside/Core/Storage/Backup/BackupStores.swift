import Foundation
import SwiftData

/// Every place the app saves to, for reading all of it into a backup and writing one back.
///
/// It opens the files itself and works on whole rows, so it needs none of the screens' lists. After
/// writing, those lists are out of date and have to be made again.
@MainActor struct BackupStores {
    /// Nil is where the app keeps its files. Tests name a folder of their own.
    var folder: URL?
    var defaults = UserDefaults.standard

    /// Fails if any one of the files can't be read. A backup with something missing is worse than none.
    func read(version: String, now: Date = .now) throws -> Backup {
        var backup = Backup(app: version, made: now)
        for file in ItemFile.allCases {
            let context = ModelContext(try file.container(in: folder))
            let rows = try context.fetch(FetchDescriptor<StoredItem>(sortBy: [SortDescriptor(\.created)]))
            backup.items[file.rawValue] = rows.map { Backup.Row(id: $0.id, created: $0.created, data: $0.data) }
        }
        let context = ModelContext(try TimerStore.container(in: folder))
        backup.timers = try context.fetch(FetchDescriptor<StoredTimer>(sortBy: [SortDescriptor(\.order)]))
            .map { Backup.Row(id: $0.id, created: nil, data: $0.data) }
        backup.settings = SavedSettings.read(from: defaults)
        backup.settingsLookedFor = SavedSettings.backedUp.sorted() + SavedSettings.backedUpFamilies
        return backup
    }

    /// Makes everything the same as in the backup. Doing it twice gives the same result, so it can be
    /// started again after it was cut off. A kind of thing that the backup knows nothing of, because it
    /// is from before the app had it, is left alone.
    ///
    /// `step` is called before each file, and only tests use it.
    func write(_ backup: Backup, step: (String) throws -> Void = { _ in }) throws {
        for file in ItemFile.allCases {
            guard let rows = backup.items[file.rawValue] else { continue }
            try step(file.rawValue)
            let context = ModelContext(try file.container(in: folder))
            context.autosaveEnabled = false
            // Each file changes in one go, or not at all.
            var old = Dictionary(
                try context.fetch(FetchDescriptor<StoredItem>()).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            for row in rows {
                let created = row.created ?? backup.made
                if let known = old.removeValue(forKey: row.id) {
                    (known.created, known.data) = (created, row.data)
                } else {
                    context.insert(StoredItem(id: row.id, created: created, data: row.data))
                }
            }
            old.values.forEach(context.delete)
            try context.save()
        }
        try step(TimerStore.name)
        try writeTimers(backup.timers)
        try step("settings")
        SavedSettings.write(backup, to: defaults)
    }

    private func writeTimers(_ rows: [Backup.Row]) throws {
        let context = ModelContext(try TimerStore.container(in: folder))
        context.autosaveEnabled = false
        var old = Dictionary(
            try context.fetch(FetchDescriptor<StoredTimer>()).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for (order, row) in rows.enumerated() {
            if let known = old.removeValue(forKey: row.id) {
                (known.order, known.data) = (order, row.data)
            } else {
                context.insert(StoredTimer(id: row.id, order: order, data: row.data))
            }
        }
        old.values.forEach(context.delete)
        try context.save()
    }
}
