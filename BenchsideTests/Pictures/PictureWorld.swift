import Foundation
import Lexicon
import SwiftUI

@testable import Benchside

/// Everything a screen asks for, made up and kept in memory. No file of the app is opened: the lists
/// are plain arrays, and the settings go to a separate place that is emptied each time.
@MainActor final class PictureWorld {
    enum Filling { case empty, full }

    static let settingsName = "screen-pictures"

    let lexicon: LabLexicon
    let defaults: UserDefaults
    let board: TimerBoard
    let log: SessionLog
    let topics: TopicBook
    let week: MyWeek
    let stocks: ItemKeeper<Stock>
    let locations: LocationBook
    let pipettes: ItemKeeper<Pipette>
    let tubes: ItemKeeper<Tube>
    let mixes = ItemKeeper<MixSheet>(store: FakeItemStore())
    let plates = ItemKeeper<PlateSheet>(store: FakeItemStore())
    let undo = UndoDesk()
    let profile: ProfileKeeper
    let protocols: ItemKeeper<SavedProtocol>
    let desk: ProtocolDesk
    let inbox = ProtocolInbox()
    let dayBook: DayBook
    let leaving: LeavingBook
    let shelf: StarterShelf
    let lab = LabThings(inMemory: true)
    let calendar: CalendarBook
    let guide: StepGuide
    let thaw: ThawBook
    let reminders: ReminderBook
    let voices: VoiceCatalog
    let flow: VoiceFlow
    let materials: MaterialDesk

    // Things that screens are opened on.
    let freezer = Location(name: "Freezer 2", kind: .freezer)
    let box: Location
    let example: SavedProtocol
    let pastSession: Session

    init(_ filling: Filling = .full, atBench: Bool = false) throws {
        let isFull = filling == .full
        lexicon = try LabLexicon.bundled()
        UserDefaults().removePersistentDomain(forName: Self.settingsName)
        defaults = UserDefaults(suiteName: Self.settingsName) ?? UserDefaults()
        defaults.set(true, forKey: "account.offered")

        box = Location(name: "Plasmid box", inside: freezer.id, kind: .box, grid: GridShape(rows: 9, columns: 9))
        example = SavedProtocol(bench: try BenchProtocol(PictureData.example), isFavorite: true)
        pastSession = try PictureData.pastSession(example)

        let places = FakeItemStore<Location>()
        let bottles = FakeItemStore<Stock>()
        let library = FakeItemStore<SavedProtocol>()
        let sessions = FakeItemStore<Session>()
        let notes = FakeItemStore<LogEntry>()
        let topicStore = FakeItemStore<Topic>()
        let rack = FakeItemStore<Pipette>()
        let tubeStore = FakeItemStore<Tube>()
        if isFull {
            let fridge = Location(name: "Fridge by the door", kind: .fridge)
            places.saved = [
                freezer, box, fridge, Location(name: "Top shelf", inside: fridge.id, kind: .shelf),
                Location(name: "Room 12", kind: .room),
            ]
            bottles.saved = try PictureData.bottles(box: box.id, fridge: fridge.id)
            library.saved = [
                example, SavedProtocol(bench: try BenchProtocol(PictureData.other)),
                SavedProtocol(bench: try BenchProtocol(PictureData.longName)),
            ]
            sessions.saved = [pastSession, try PictureData.olderSession()]
            notes.saved = PictureData.looseNotes
            topicStore.saved = [Topic(name: "Example topic"), Topic(name: "Side project")]
            rack.saved = PictureData.pipettes
            tubeStore.saved = [Tube(size: Volume(1.5, .milliliters)), Tube(size: Volume(50, .milliliters))]
        }
        if atBench {
            var now = Session(startedAt: .now.addingTimeInterval(-47 * 60))
            try now.add(LogEntry(.note(Note("Tube 4 looks a bit cloudy")), at: .now.addingTimeInterval(-20 * 60)))
            sessions.saved.append(now)
        }

        board = TimerBoard(alerts: NoAlerts(), store: FakeTimerStore())
        log = SessionLog(sessions: sessions, notes: notes)
        topics = TopicBook(keeper: ItemKeeper(store: topicStore), log: log)
        week = MyWeek(
            log: log, marks: FakeItemStore(), meetings: FakeItemStore(), drafts: FakeItemStore(), defaults: defaults)
        stocks = ItemKeeper(store: bottles)
        locations = LocationBook(keeper: ItemKeeper(store: places), holders: [stocks, lab.kits])
        pipettes = ItemKeeper(store: rack)
        tubes = ItemKeeper(store: tubeStore)
        profile = ProfileKeeper(defaults: defaults)
        if isFull {
            profile.profile = Profile(name: "Sam Example", fields: [.molecularBiology], experience: .someExperience, isAccount: true)
        }
        protocols = ItemKeeper(store: library)
        desk = ProtocolDesk(runs: FakeItemStore(), library: protocols, timers: board, log: log, startsTimers: { false })
        materials = MaterialDesk(desk: desk, library: protocols, shelf: stocks, book: locations, lab: lab, lexicon: lexicon)
        dayBook = DayBook(library: protocols, desk: desk, board: board, defaults: defaults)
        leaving = LeavingBook(defaults: defaults)
        defaults.set(["work"], forKey: "calendars.ticked")
        calendar = CalendarBook(reader: PictureData.calendars, week: week, defaults: defaults)
        guide = StepGuide(desk: desk, library: protocols, board: board)
        thaw = ThawBook(book: dayBook, alerts: NoAlerts(), defaults: defaults)
        reminders = ReminderBook(alerts: NoAlerts(), defaults: defaults)
        dayBook.sources = DaySources(week: week, calendar: calendar, reminders: reminders, board: board, defaults: defaults)
        dayBook.sources.thaws = { [thaw] in thaw.list }
        shelf = StarterShelf.bundled()
        voices = VoiceCatalog(defaults: defaults)
        // A listener that never opens the microphone, and a speaker that says nothing.
        flow = VoiceFlow(
            parser: IntentParser(lexicon: lexicon), listener: FakeListener(), speaker: FakeSpeaker(), phrases: [])
        let helper = BenchHelper(board: board, log: log)
        flow.carryOut = { helper.carryOut($0) }
        if isFull { try fillWeekAndShelf() }
    }

    /// A meeting to get ready for, a question, something to do, and a few things on the shelf.
    private func fillWeekAndShelf() throws {
        var meeting = LabMeeting(day: CalendarDay(.now.addingTimeInterval(2 * 24 * 3600)))
        meeting.add(LabMeeting.Point(.did, "Ran the example twice"))
        meeting.add(LabMeeting.Point(.saw, "The second tube took longer to clear"))
        meeting.add(LabMeeting.Point(.next, "Try it with half the volume"))
        week.put(meeting)
        week.put(LabMeeting(kind: .oneToOne, day: CalendarDay(.now.addingTimeInterval(-9 * 24 * 3600))))
        week.addQuestion("Is two minutes long enough?")
        week.addToDo("Order more tips")
        week.addToDo("Label the new box")

        let day = CalendarDay(.now.addingTimeInterval(-6 * 24 * 3600))
        lab.kits.put(ReagentKit(name: "Example kit", setup: [.init(text: "Buffer B mixed", day: day)], expires: CalendarDay.today.adding(12)))
        lab.kits.put(ReagentKit(name: "Another kit"))
        for name in ["Tips, 200 µL", "Gloves", "Buffer A"] { lab.low.put(LowItem(name: name, day: day)) }
        lab.recipes.put(try PictureData.recipe())
        lab.recipes.put(Recipe(name: "Example mix B", volume: Volume(1, .milliliters), parts: []))
    }

    /// One for all pictures. Its folder is never made, because nothing is backed up or restored.
    private static let door: LabDoor = {
        let folder = FileManager.default.temporaryDirectory.appending(path: "picture-backup")
        return LabDoor(
            restorer: BackupRestorer(
                stores: BackupStores(folder: folder), folder: folder.appending(path: "Before restore"), version: BackupFixtures.version))
    }()

    /// One that runs, one that is paused and one that is done.
    func startTimers() throws {
        try board.start(name: "Heat block", duration: TimeSpan(12, .minutes))
        let paused = try board.start(name: "Second wash, plate 2", duration: TimeSpan(95, .minutes))
        board.pause(paused)
        try board.start(name: "Spin", duration: TimeSpan(0.2, .seconds))
    }

    /// A run of the example, `steps` steps in.
    func run(steps: Int = 0) throws -> UUID {
        let id = try desk.start(example)
        for _ in 0..<steps { try desk.next(id) }
        return id
    }

    /// A run whose times and numbers are only in the words.
    func wordyRun(steps: Int) throws -> UUID {
        guard let saved = protocols[try protocols.add(PictureData.wordy)] else { throw CocoaError(.fileNoSuchFile) }
        let id = try desk.start(saved)
        for _ in 0..<steps { try desk.next(id) }
        return id
    }

    /// Materials that show each kind of row: saved, near its expiry date, low, several, and not saved.
    func addMaterials() throws {
        guard var item = protocols[example.id] else { return }
        _ = try item.bench.edit {
            $0.materials += [Material(name: "Kanamycin"), Material(name: "Tris"), Material(name: "Control"), Material(name: "Ice")]
        }
        protocols.put(item)
        for (name, days) in [("Kanamycin", 12), ("Control", -4)] {
            guard var bottle = stocks.items.first(where: { $0.name == name }) else { continue }
            bottle.expires = CalendarDay.today.adding(days)
            stocks.put(bottle)
        }
        stocks.put(Stock(name: "Tris", concentration: try LabelConcentration(0.5, .molar), location: box.id, spot: Well(row: 7, column: 7)))
    }

    /// A run that is over, with the bottles it used.
    func finishedRun() throws -> UUID {
        try addMaterials()
        guard let item = protocols[example.id] else { throw CancellationError() }
        let id = try desk.start(item)
        for row in materials.list(.run(id)).rows { materials.toggle(row, .run(id)) }
        for _ in item.content.steps { try desk.next(id) }
        try desk.finish(id)
        return id
    }

    /// The view with everything it can ask for around it, the way `BenchsideApp` and `RootView` do it.
    func around(_ view: some View) -> AnyView {
        AnyView(
            view
                .environment(stocks).environment(locations).environment(pipettes).environment(tubes).environment(mixes)
                .environment(profile).environment(voices).environment(log).environment(topics).environment(week)
                .environment(protocols).environment(desk).environment(inbox).environment(dayBook).environment(leaving)
                .environment(shelf).environment(board).environment(lab).environment(calendar).environment(guide)
                .environment(thaw).environment(reminders).environment(flow).environment(plates).environment(undo).environment(materials)
                .environment(\.lexicon, lexicon)
                .environment(Self.door)
                .tint(Look.accent)
                // Every drawing is in its place at once, so two runs give the same picture.
                .environment(\.littleMovements, false)
                .defaultAppStorage(defaults))
    }
}
