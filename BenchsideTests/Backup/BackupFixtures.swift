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
                Stock(name: "\(name) µ \"quoted\"", concentration: strength, note: "Line\nbreak", location: place, spot: .init(row: 2, column: 3), initials: "AT").counted(),
                Stock(name: "\(name) B"))
        case .sessions: return try saved(WeekFixtures.session([WeekFixtures.note(name), WeekFixtures.step(name)]))
        case .notes: return try saved(LogEntry(WeekFixtures.note(name, [.question]), at: ProtocolFixtures.start))
        case .topics: return try saved(Topic(name: name, protocols: [UUID()]))
        case .locations: return try saved(Location(id: place, name: name, kind: .box, grid: GridShape(rows: 9, columns: 9)))
        case .protocols: return try saved(SavedProtocol(bench: ProtocolFixtures.saved([name]), isFavorite: true))
        case .runs:
            var run = FollowedRun(run: try ProtocolFixtures.run([name]))
            let bottle = Stock(name: name, concentration: try LabelConcentration(10, .fold), note: "lot 14", expires: try WeekFixtures.day(2027, 1, 9))
            run.bottles = [UsedBottle(bottle, for: Material(name: name), at: ProtocolFixtures.start)]
            return try saved(run)
        case .noteMarks:
            var mark = NoteMark(id: UUID())
            mark.answer = name
            return try saved(mark)
        case .meetings:
            var meeting = LabMeeting(day: try WeekFixtures.day(2026, 12, 23))
            meeting.add(.init(.did, name))
            meeting.event = EventLink(.example(name, start: ProtocolFixtures.start, external: "\(name) on the server"))
            return try saved(meeting)
        case .methods: return try saved(MethodsDraft(id: UUID(), text: name))
        case .pipettes: return try saved(Pipette(name: name, smallest: Volume(2, .microliters), largest: Volume(20, .microliters)))
        case .tubes: return try saved(Tube(size: Volume(1.5, .milliliters)))
        case .mixes:
            var mix = MixSheet()
            mix.reagents = [.init(name: name, volume: "2.5")]
            (mix.name, mix.plate, mix.used) = (name, mix.id, ProtocolFixtures.start)
            return try saved(mix)
        case .kits:
            var kit = try ReagentKit(name: name).adding("Buffer added", on: WeekFixtures.day(2026, 12, 23))
            kit.expires = try WeekFixtures.day(2027, 6, 30)
            kit.location = place
            kit.spot = .init(row: 1, column: 1)
            return try saved(kit)
        case .low:
            let day = try WeekFixtures.day(2026, 12, 23)
            return try saved(LowItem(name: name, day: day), LowItem(name: "\(name) bottle", day: day, bottle: Stock(name: name, location: place)))
        case .plates:
            var plate = PlateSheet(shape: GridShape(rows: 8, columns: 12))
            plate.map.name = name
            plate.map.addSamples("\(name) 1, \(name) 2")
            plate.map.volume = Volume(10, .microliters)
            _ = plate.tap(Well(row: 0, column: 1), at: ProtocolFixtures.start)
            plate.stage = .filling
            if let first = plate.map.samples.first { plate.tapCap(first) }
            return try saved(plate)
        case .recipes:
            let parts: [Recipe.Amount] = [
                .concentration(try LabelConcentration(2, .fold)), .volume(Volume(5, .milliliters)), .mass(Mass(1, .grams)),
            ]
            return try saved(Recipe(name: name, volume: Volume(50, .milliliters), parts: parts.map { .init(name: name, amount: $0) }))
        }
    }

    /// Every setting has a value of some kind, and the two lists of names end in something.
    static func settings(_ name: String) throws -> [String: SettingValue] {
        var all: [String: SettingValue] = [:]
        for key in SavedSettings.backedUp { all[key] = .text("\(name) \(key)") }
        for family in SavedSettings.backedUpFamilies { all[family + "example"] = .whole(name.count) }
        all["profile"] = .data(try JSONEncoder().encode(Profile(name: name, fields: [.chemistry])))
        // With a time to leave, a thing to get ready, and a thing to thaw.
        var plan = DayPlan(startsAt: ProtocolFixtures.start)
        plan.leave = 17 * 60
        plan.prep = ["\(name) plate": .init(at: ProtocolFixtures.at(60), isSettled: true)]
        all["day.plan"] = .data(try JSONEncoder().encode(plan))
        var thaw = ThawList()
        thaw.isOn = true
        thaw.add(name, to: UUID(uuidString: "00000000-0000-0000-0000-000000000001") ?? UUID())
        all["thaw.list"] = .data(try JSONEncoder().encode(thaw))
        var reminders = ReminderList()
        reminders.put(PlannedReminder(words: name, at: ProtocolFixtures.start, gap: 3600, times: 3))
        all["reminders.list"] = .data(try JSONEncoder().encode(reminders))
        all["labels.done"] = .whole(3)
        var tally = Tally()
        tally.name = name
        tally.add()
        all["tally"] = tally.saved.map { .data($0) }
        all["voice.speaksUp.settled"] = .list([name])
        all["jokesOff"] = .flag(true)
        all["week.catchUp.putAway"] = .date(ProtocolFixtures.at(0.123456))
        return all
    }
}

private extension Stock {
    /// Thawed twice, with the person's own limit.
    func counted() throws -> Stock {
        var stock = try thawed(on: WeekFixtures.day(2026, 12, 22)).thawed(on: WeekFixtures.day(2026, 12, 23))
        stock.thawLimit = 5
        stock.expires = try WeekFixtures.day(2027, 1, 9)
        return stock
    }
}
