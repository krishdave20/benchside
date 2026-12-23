import Foundation
import SwiftData

struct SavedTimers: Hashable, Sendable {
    var runs: [TimerRun]
    /// How many could not be read. They are dropped at the next save.
    var unreadable: Int
}

@MainActor protocol TimerStoring: AnyObject {
    func load() throws -> SavedTimers
    /// Replaces everything saved with `runs`.
    func save(_ runs: [TimerRun]) throws
}

/// A row in the database. The run goes in as JSON, so `TimerRun` need not know about SwiftData.
@Model final class StoredTimer {
    @Attribute(.unique) var id: UUID
    var order: Int
    var data: Data

    init(id: UUID, order: Int, data: Data) {
        self.id = id
        self.order = order
        self.data = data
    }
}

@MainActor final class TimerStore: TimerStoring {
    private let context: ModelContext

    init(container: ModelContainer) {
        context = ModelContext(container)
        // Saved by hand, so a failure can be reported.
        context.autosaveEnabled = false
    }

    /// `cloudKitDatabase: .none` keeps SwiftData from ever syncing, whatever the project allows.
    /// Tests name a folder of their own, to stay out of the app's real files.
    static func container(inMemory: Bool = false, in folder: URL? = nil) throws -> ModelContainer {
        let schema = Schema([StoredTimer.self])
        let place = if let folder {
            ModelConfiguration(name, schema: schema, url: folder.appending(path: "\(name).store"), cloudKitDatabase: .none)
        } else {
            ModelConfiguration(name, schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        }
        return try ModelContainer(for: schema, configurations: place)
    }

    /// The app's first name. Changing it would lose the timers people already have.
    nonisolated static let name = "Benchside"

    func load() throws -> SavedTimers {
        let rows = try context.fetch(FetchDescriptor<StoredTimer>(sortBy: [SortDescriptor(\.order)]))
        let runs = rows.compactMap { try? JSONDecoder().decode(TimerRun.self, from: $0.data) }
        return SavedTimers(runs: runs, unreadable: rows.count - runs.count)
    }

    func save(_ runs: [TimerRun]) throws {
        do {
            let rows = try context.fetch(FetchDescriptor<StoredTimer>())
            var known = Dictionary(rows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            for (order, run) in runs.enumerated() {
                let data = try JSONEncoder().encode(run)
                if let row = known.removeValue(forKey: run.id) {
                    row.order = order
                    row.data = data
                } else {
                    context.insert(StoredTimer(id: run.id, order: order, data: data))
                }
            }
            known.values.forEach(context.delete)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}
