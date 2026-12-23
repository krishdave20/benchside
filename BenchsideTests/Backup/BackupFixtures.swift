import Foundation
import SwiftData
import Testing

@testable import Benchside

/// An app's worth of saved things in a folder of its own, so no test touches the real files.
@MainActor final class BackupPhone {
    let folder: URL
    let defaults: UserDefaults
    private let suite = "backup.\(UUID())"

    init() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "backup-\(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defaults = try #require(UserDefaults(suiteName: suite))
    }

    /// Call at the end of a test, once nothing reads the files any more.
    func clear() {
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: folder)
    }

    var stores: BackupStores { BackupStores(folder: folder, defaults: defaults) }
    var restorer: BackupRestorer {
        BackupRestorer(stores: stores, folder: folder.appending(path: "Before restore"), version: BackupFixtures.version)
    }

    func read() throws -> Backup { try stores.read(version: BackupFixtures.version, now: ProtocolFixtures.start) }

    /// One of everything, with `name` in the words, so two phones can be told apart.
    func fill(_ name: String) throws {
        for file in ItemFile.allCases {
            let context = ModelContext(try file.container(in: folder))
            for (index, item) in try BackupFixtures.items(file, name).enumerated() {
                context.insert(StoredItem(id: item.id, created: ProtocolFixtures.at(Double(index)), data: item.data))
            }
            try context.save()
        }
        try TimerStore(container: TimerStore.container(in: folder)).save([
            TimerRun(name: "\(name) 1", duration: TimeSpan(5, .minutes), start: ProtocolFixtures.start),
            TimerRun(name: "\(name) 2", program: ProtocolFixtures.minutes(10), start: ProtocolFixtures.start),
        ])
        for (key, value) in try BackupFixtures.settings(name) { defaults.set(value.object, forKey: key) }
    }
}

enum BackupFixtures {
    static let version = "0.1.10"

    struct Item { let id: UUID, data: Data }

    /// Something real for each file. A new file does not compile until it has an example here.
    @MainActor static func items(_ file: ItemFile, _ name: String) throws -> [Item] {
        func saved<Thing: Codable & Identifiable>(_ things: Thing...) throws -> [Item] where Thing.ID == UUID {
            try things.map { Item(id: $0.id, data: try JSONEncoder().encode($0)) }
        }
        let place = UUID()
        switch file {
        case .stocks:
            let strength = try LabelConcentration(50, .milligramsPerMilliliter)
            return try saved(
                Stock(name: "\(name) µ \"quoted\"", concentration: strength, note: "Line\nbreak", location: place, initials: "AT"),
                Stock(name: "\(name) B", concentration: strength))
        case .sessions: return try saved(WeekFixtures.session([WeekFixtures.note(name), WeekFixtures.step(name)]))
        case .notes: return try saved(LogEntry(WeekFixtures.note(name, [.question]), at: ProtocolFixtures.start))
        case .topics: return try saved(Topic(name: name, protocols: [UUID()]))
        case .locations: return try saved(Location(id: place, name: name, kind: .box, grid: GridShape(rows: 9, columns: 9)))
        case .protocols: return try saved(SavedProtocol(bench: ProtocolFixtures.saved([name]), isFavorite: true))
        case .runs: return try saved(FollowedRun(run: ProtocolFixtures.run([name])))
        case .noteMarks:
            var mark = NoteMark(id: UUID())
            mark.answer = name
            return try saved(mark)
        case .meetings:
            var meeting = LabMeeting(day: try WeekFixtures.day(2026, 12, 23))
            meeting.add(.init(.did, name))
            return try saved(meeting)
        case .methods: return try saved(MethodsDraft(id: UUID(), text: name))
        case .pipettes: return try saved(Pipette(name: name, smallest: Volume(2, .microliters), largest: Volume(20, .microliters)))
        case .tubes: return try saved(Tube(size: Volume(1.5, .milliliters)))
        case .mixes:
            var mix = MixSheet()
            mix.reagents = [.init(name: name, volume: "2.5")]
            return try saved(mix)
        }
    }

    /// Every setting has a value of some kind, and the two lists of names end in something.
    static func settings(_ name: String) throws -> [String: SettingValue] {
        var all: [String: SettingValue] = [:]
        for key in SavedSettings.backedUp { all[key] = .text("\(name) \(key)") }
        for family in SavedSettings.backedUpFamilies { all[family + "example"] = .whole(name.count) }
        all["profile"] = .data(try JSONEncoder().encode(Profile(name: name, fields: [.chemistry])))
        all["jokesOff"] = .flag(true)
        all["starters.hidden"] = .list([name, "other"])
        all["week.catchUp.putAway"] = .date(ProtocolFixtures.at(0.123456))
        return all
    }
}
