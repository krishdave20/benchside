import Foundation
import SwiftData

struct SavedItems<Item: Sendable>: Sendable {
    var items: [Item]
    /// How many could not be read. They stay in the file, in case a later version can read them.
    var unreadable: Int
}

/// Saves things one at a time. `Item` is a type parameter of the protocol, so a store of
/// bottles is written `any ItemStoring<Stock>`.
@MainActor protocol ItemStoring<Item>: AnyObject {
    associatedtype Item: Codable & Identifiable & Sendable where Item.ID == UUID
    func load() throws -> SavedItems<Item>
    func save(_ item: Item) throws
    func delete(_ id: UUID) throws
}

/// A row in the database. The item goes in as JSON, so models need not know about SwiftData.
@Model final class StoredItem {
    @Attribute(.unique) var id: UUID
    var created: Date
    var data: Data

    init(id: UUID, created: Date, data: Data) {
        self.id = id
        self.created = created
        self.data = data
    }
}

/// Each kind of item has its own file, apart from the timers. A problem with one cannot lose
/// the others.
///
/// The backup goes through `allCases`, so a file added here is backed up without anything else to do.
enum ItemFile: String, CaseIterable {
    case stocks = "Stocks"
    case sessions = "Sessions"
    case notes = "Notes"
    case topics = "Topics"
    case locations = "Locations"
    case protocols = "Protocols"
    case runs = "ProtocolRuns"
    case noteMarks = "NoteMarks"
    case meetings = "Meetings"
    case methods = "MethodsDrafts"
    case pipettes = "Pipettes"
    case tubes = "Tubes"
    case mixes = "Mixes"
    case kits = "Kits"
    case low = "RunningLow"
    case recipes = "Recipes"
    case plates = "Plates"

    /// `cloudKitDatabase: .none` keeps SwiftData from ever syncing, whatever the project allows.
    /// Tests name a folder of their own, to stay out of the app's real files.
    func container(inMemory: Bool = false, in folder: URL? = nil) throws -> ModelContainer {
        let schema = Schema([StoredItem.self])
        let place = if let folder {
            ModelConfiguration(rawValue, schema: schema, url: folder.appending(path: "\(rawValue).store"), cloudKitDatabase: .none)
        } else {
            ModelConfiguration(rawValue, schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        }
        return try ModelContainer(for: schema, configurations: place)
    }
}

@MainActor final class ItemStore<Item: Codable & Identifiable & Sendable>: ItemStoring where Item.ID == UUID {
    private let context: ModelContext

    init(container: ModelContainer) {
        context = ModelContext(container)
        // Saved by hand, so a failure can be reported.
        context.autosaveEnabled = false
    }

    func load() throws -> SavedItems<Item> {
        let rows = try context.fetch(FetchDescriptor<StoredItem>(sortBy: [SortDescriptor(\.created)]))
        let items = rows.compactMap { try? JSONDecoder().decode(Item.self, from: $0.data) }
        return SavedItems(items: items, unreadable: rows.count - items.count)
    }

    func save(_ item: Item) throws {
        try change {
            let data = try JSONEncoder().encode(item)
            if let row = try row(item.id) {
                row.data = data
            } else {
                context.insert(StoredItem(id: item.id, created: .now, data: data))
            }
        }
    }

    func delete(_ id: UUID) throws {
        try change { try row(id).map(context.delete) }
    }

    private func row(_ id: UUID) throws -> StoredItem? {
        try context.fetch(FetchDescriptor<StoredItem>(predicate: #Predicate { $0.id == id })).first
    }

    private func change(_ body: () throws -> Void) throws {
        do {
            try body()
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}
